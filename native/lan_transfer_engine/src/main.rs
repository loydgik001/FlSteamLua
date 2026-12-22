#![cfg_attr(windows, windows_subsystem = "windows")]

use anyhow::{Context, Result, ensure};
use lan_transfer_engine::{ENGINE_PROTOCOL, engine::Engine};
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    io::{BufRead, Read, Write},
    path::PathBuf,
    sync::Arc,
};
use tokio::sync::{Semaphore, mpsc};

#[derive(Deserialize)]
struct Request {
    id: Value,
    method: String,
    #[serde(default)]
    params: Value,
}

#[tokio::main(flavor = "multi_thread")]
async fn main() {
    if let Err(error) = run().await {
        eprintln!("Transfer engine: {error:#}");
        std::process::exit(1);
    }
}

async fn run() -> Result<()> {
    let mut args = std::env::args_os().skip(1);
    ensure!(
        args.next().as_deref() == Some(std::ffi::OsStr::new("--data-dir")),
        "Usage: lan_transfer_engine --data-dir <directory>"
    );
    let root = PathBuf::from(args.next().context("Engine data directory is required")?);
    ensure!(args.next().is_none(), "Unexpected process argument");
    let (engine, mut events) = Engine::new(&root)?;
    let (input, mut requests) = mpsc::channel::<Result<Vec<u8>>>(32);
    std::thread::spawn(move || {
        let stdin = std::io::stdin();
        let mut reader = stdin.lock();
        loop {
            let mut line = Vec::new();
            match reader
                .by_ref()
                .take(8 * 1024 * 1024 + 1)
                .read_until(b'\n', &mut line)
            {
                Ok(0) => break,
                Ok(_) => {
                    if line.len() > 8 * 1024 * 1024 {
                        if input
                            .blocking_send(Err(anyhow::anyhow!("Engine request exceeds 8 MiB")))
                            .is_err()
                        {
                            break;
                        }
                        while let Ok(buffer) = reader.fill_buf() {
                            let end = buffer.iter().position(|b| *b == b'\n').map(|i| i + 1);
                            let count = buffer.len();
                            if count == 0 {
                                break;
                            }
                            reader.consume(end.unwrap_or(count));
                            if end.is_some() {
                                break;
                            }
                        }
                    } else if input.blocking_send(Ok(line)).is_err() {
                        break;
                    }
                }
                Err(error) => {
                    let _ = input.blocking_send(Err(error.into()));
                    break;
                }
            }
        }
    });
    let (output, mut lines) = mpsc::channel::<Value>(512);
    let writer = std::thread::spawn(move || -> Result<()> {
        let stdout = std::io::stdout();
        let mut writer = std::io::BufWriter::new(stdout.lock());
        while let Some(value) = lines.blocking_recv() {
            serde_json::to_writer(&mut writer, &value)?;
            writer.write_all(b"\n")?;
            writer.flush()?;
        }
        Ok(())
    });
    let event_output = output.clone();
    let forwarder = tokio::spawn(async move {
        while let Some(event) = events.recv().await {
            if event_output
                .send(json!({"event": event.name, "data": event.data}))
                .await
                .is_err()
            {
                break;
            }
        }
    });
    output
        .send(json!({"event":"ready", "data":{"engineProtocol":ENGINE_PROTOCOL}}))
        .await?;
    let limit = Arc::new(Semaphore::new(16));
    let mut tasks = tokio::task::JoinSet::new();
    let controls = Arc::new(Semaphore::new(4));
    loop {
        let line = tokio::select! {
            line=requests.recv()=>match line{Some(line)=>line,None=>break},
            _=tasks.join_next(),if !tasks.is_empty()=>continue,
        };
        let request: Request = match line.and_then(|line| Ok(serde_json::from_slice(&line)?)) {
            Ok(request) => request,
            Err(error) => {
                output
                    .send(json!({"error":{"code":"invalid_json", "message":error.to_string()}}))
                    .await?;
                continue;
            }
        };
        if request.method == "shutdown" {
            output
                .send(json!({"id":request.id,"result":{"stopping":true}}))
                .await?;
            break;
        }
        let control = request.method.starts_with("session.")
            || request.method.starts_with("batch.")
            || request.method.starts_with("offer.");
        let permit = match (if control {
            controls.clone()
        } else {
            limit.clone()
        })
        .try_acquire_owned()
        {
            Ok(permit) => permit,
            Err(_) => {
                output.send(json!({"id":request.id,"error":{"code":"busy","message":"Too many concurrent engine requests"}})).await?;
                continue;
            }
        };
        let engine = engine.clone();
        let output = output.clone();
        tasks.spawn(async move {
            let _permit = permit;
            let response = match engine.execute(&request.method, request.params).await {
                Ok(result) => json!({"id":request.id,"result":result}),
                Err(error) => json!({"id":request.id,"error":{"code":"engine_error","message":format!("{error:#}")}}),
            };
            let _ = output.send(response).await;
        });
    }
    engine.close().await?;
    while tasks.join_next().await.is_some() {}
    forwarder.abort();
    let _ = forwarder.await;
    drop(output);
    writer
        .join()
        .map_err(|_| anyhow::anyhow!("Engine output thread failed"))??;
    Ok(())
}
