use crate::{
    engine::Engine,
    wire::{DeviceInfo, PrepareUpload, SessionQuery, UploadQuery},
};
use anyhow::{Result, ensure};
use axum::{
    Extension, Json, Router,
    body::Body,
    extract::{DefaultBodyLimit, Query, Request, State},
    http::{HeaderMap, StatusCode},
    middleware::{self, Next},
    response::{IntoResponse, Response},
    routing::{get, post},
};
use hyper_util::{
    rt::{TokioExecutor, TokioIo},
    server::conn::auto::Builder,
    service::TowerToHyperService,
};
use sha2::{Digest, Sha256};
use std::{net::SocketAddr, sync::Arc, time::Duration};
use tokio::{net::TcpListener, task::JoinSet};
use tokio_rustls::TlsAcceptor;
use tokio_util::sync::CancellationToken;

#[derive(Clone)]
pub struct Remote {
    pub address: SocketAddr,
    pub fingerprint: String,
    pub protocol: String,
    pub tls_version: String,
    pub tls_cipher: String,
}

pub struct HttpError(pub StatusCode, pub String);

impl IntoResponse for HttpError {
    fn into_response(self) -> Response {
        (self.0, Json(serde_json::json!({"message": self.1}))).into_response()
    }
}

impl From<anyhow::Error> for HttpError {
    fn from(error: anyhow::Error) -> Self {
        Self(StatusCode::BAD_REQUEST, error.to_string())
    }
}

pub async fn serve(
    engine: Arc<Engine>,
    listener: TcpListener,
    cancel: CancellationToken,
) -> Result<()> {
    let acceptor = TlsAcceptor::from(engine.identity.server_config()?);
    let router = Router::new()
        .route("/api/localsend/v2/info", get(info))
        .route("/api/localsend/v2/register", post(register))
        .route(
            "/api/localsend/v2/prepare-upload",
            post(prepare).route_layer(middleware::from_fn_with_state(
                engine.clone(),
                limit_prepare,
            )),
        )
        .route("/api/localsend/v2/upload", post(upload))
        .route("/api/localsend/v2/cancel", post(cancel_session))
        .route("/api/flsteamlua/v1/status", get(status))
        .route("/api/flsteamlua/v1/finish", post(finish))
        .layer(DefaultBodyLimit::max(64 * 1024 * 1024))
        .with_state(engine);
    let mut connections = JoinSet::new();
    let connection_limit = Arc::new(tokio::sync::Semaphore::new(64));
    loop {
        tokio::select! {
            _ = cancel.cancelled() => break,
            result = listener.accept() => {
                let (stream, address) = result?;
                let Ok(permit) = connection_limit.clone().try_acquire_owned() else { continue; };
                stream.set_nodelay(true)?;
                let acceptor = acceptor.clone();
                let router = router.clone();
                let cancel = cancel.clone();
                connections.spawn(async move {
                    let _permit = permit;
                    let tls = tokio::select! {
                        _ = cancel.cancelled() => return,
                        result = tokio::time::timeout(Duration::from_secs(8), acceptor.accept(stream)) => {
                            match result { Ok(Ok(tls)) => tls, _ => return }
                        }
                    };
                    let Some(cert) = tls.get_ref().1.peer_certificates().and_then(|c| c.first()) else { return; };
                    let fingerprint = hex::encode(Sha256::digest(cert.as_ref()));
                    let connection=tls.get_ref().1;
                    let protocol=if connection.alpn_protocol()==Some(b"h2"){"http2"}else{"http1.1"}.to_owned();
                    let tls_version=format!("{:?}",connection.protocol_version().unwrap());
                    let tls_cipher=format!("{:?}",connection.negotiated_cipher_suite().unwrap().suite());
                    let service = router.layer(Extension(Remote { address, fingerprint,protocol,tls_version,tls_cipher }));
                    let mut builder = Builder::new(TokioExecutor::new());
                    builder.http2().initial_stream_window_size(8 * 1024 * 1024)
                        .initial_connection_window_size(64 * 1024 * 1024).max_concurrent_streams(32);
                    let connection = builder.serve_connection_with_upgrades(TokioIo::new(tls), TowerToHyperService::new(service));
                    tokio::pin!(connection);
                    tokio::select! { _ = cancel.cancelled() => {}, _ = &mut connection => {} }
                });
            }
            _ = connections.join_next(), if !connections.is_empty() => {}
        }
    }
    while connections.join_next().await.is_some() {}
    Ok(())
}

async fn info(State(engine): State<Arc<Engine>>) -> Json<DeviceInfo> {
    Json(engine.info(false))
}

async fn limit_prepare(
    State(engine): State<Arc<Engine>>,
    request: Request,
    next: Next,
) -> Result<Response, HttpError> {
    let _permit = engine
        .preparations
        .clone()
        .try_acquire_owned()
        .map_err(|_| {
            HttpError(
                StatusCode::TOO_MANY_REQUESTS,
                "Too many pending game offers".to_owned(),
            )
        })?;
    Ok(next.run(request).await)
}

async fn register(
    State(engine): State<Arc<Engine>>,
    Extension(remote): Extension<Remote>,
    Json(info): Json<DeviceInfo>,
) -> Result<Json<DeviceInfo>, HttpError> {
    info.validate()?;
    if !info.fingerprint.eq_ignore_ascii_case(&remote.fingerprint) {
        return Err(HttpError(
            StatusCode::FORBIDDEN,
            "Device certificate does not match announcement".to_owned(),
        ));
    }
    engine.register_peer(info, remote.address.ip().to_string())?;
    Ok(Json(engine.info(false)))
}

async fn prepare(
    State(engine): State<Arc<Engine>>,
    Extension(remote): Extension<Remote>,
    Json(request): Json<PrepareUpload>,
) -> Result<Json<crate::wire::UploadDecision>, HttpError> {
    engine.prepare_upload(remote, request).await.map(Json)
}

async fn upload(
    State(engine): State<Arc<Engine>>,
    Extension(remote): Extension<Remote>,
    Query(query): Query<UploadQuery>,
    headers: HeaderMap,
    body: Body,
) -> Result<StatusCode, HttpError> {
    engine.upload(remote, query, headers, body).await?;
    Ok(StatusCode::OK)
}

async fn cancel_session(
    State(engine): State<Arc<Engine>>,
    Extension(remote): Extension<Remote>,
    Query(query): Query<SessionQuery>,
) -> Result<Json<crate::model::Session>, HttpError> {
    engine.cancel_remote(remote, query).await.map(Json)
}

async fn status(
    State(engine): State<Arc<Engine>>,
    Extension(remote): Extension<Remote>,
    Query(query): Query<SessionQuery>,
) -> Result<Json<crate::model::Session>, HttpError> {
    engine.remote_status(remote, query).map(Json)
}

async fn finish(
    State(engine): State<Arc<Engine>>,
    Extension(remote): Extension<Remote>,
    Query(query): Query<SessionQuery>,
) -> Result<StatusCode, HttpError> {
    engine.finish_remote(remote, query).await?;
    Ok(StatusCode::ACCEPTED)
}

pub async fn response_json<T: serde::de::DeserializeOwned>(
    response: reqwest::Response,
) -> Result<T> {
    let status = response.status();
    let data = read_response(response, 64 * 1024 * 1024).await?;
    if !status.is_success() {
        let reason = serde_json::from_slice::<serde_json::Value>(&data)
            .ok()
            .and_then(|v| v.get("message").and_then(|m| m.as_str()).map(str::to_owned))
            .unwrap_or_else(|| String::from_utf8_lossy(&data).into_owned());
        anyhow::bail!("Receiver returned HTTP {status}: {reason}");
    }
    Ok(serde_json::from_slice(&data)?)
}

async fn read_response(response: reqwest::Response, limit: usize) -> Result<Vec<u8>> {
    use futures_util::StreamExt;
    if let Some(size) = response.content_length() {
        ensure!(size <= limit as u64, "Transfer response is too large");
    }
    let mut stream = response.bytes_stream();
    let mut bytes = Vec::new();
    while let Some(data) = stream.next().await {
        let data = data?;
        ensure!(
            bytes.len() + data.len() <= limit,
            "Transfer response is too large"
        );
        bytes.extend_from_slice(&data);
    }
    Ok(bytes)
}
