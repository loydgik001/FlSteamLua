// Isolates CloudRedirect's pinned DLL and Steam IPC from Flutter.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <tlhelp32.h>

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cwchar>
#include <filesystem>
#include <fcntl.h>
#include <io.h>
#include <string>
#include <vector>

namespace {

constexpr uint32_t kMaxRequestBytes = 4 * 1024 * 1024;
constexpr uint32_t kMaxResultBytes = 64 * 1024 * 1024;
#ifndef CLOUD760_WORKER_TIMEOUT_MS
#define CLOUD760_WORKER_TIMEOUT_MS 120000
#endif
constexpr DWORD kHelperTimeoutMs = CLOUD760_WORKER_TIMEOUT_MS;

using CliMain = int (*)(int, char**);
// -1 means process enumeration failed, 0 stopped, 1 running.
int SteamState() {
  HANDLE snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snapshot == INVALID_HANDLE_VALUE) return -1;
  PROCESSENTRY32W entry{};
  entry.dwSize = sizeof(entry);
  int state = 0;
  if (Process32FirstW(snapshot, &entry)) {
    do {
      if (_wcsicmp(entry.szExeFile, L"steam.exe") == 0) {
        state = 1;
        break;
      }
    } while (Process32NextW(snapshot, &entry));
  } else {
    state = -1;
  }
  CloseHandle(snapshot);
  return state;
}

std::string Utf8(const wchar_t* text) {
  const int count = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, text, -1,
                                       nullptr, 0, nullptr, nullptr);
  if (count <= 0) return {};
  std::string value(static_cast<size_t>(count), '\0');
  WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, text, -1, value.data(), count,
                      nullptr, nullptr);
  value.pop_back();
  return value;
}

bool Absolute(const wchar_t* path) {
  return std::filesystem::path(path).is_absolute();
}

bool WriteResult(const wchar_t* path, const std::string& value) {
  HANDLE output = CreateFileW(path, GENERIC_WRITE, FILE_SHARE_READ, nullptr,
                              CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (output == INVALID_HANDLE_VALUE) return false;
  const DWORD length = static_cast<DWORD>(value.size());
  DWORD written = 0;
  const bool ok = WriteFile(output, value.data(), length, &written, nullptr) &&
                  written == length && FlushFileBuffers(output);
  CloseHandle(output);
  return ok;
}

int Fail(const wchar_t* path, const char* code, int exitCode) {
  std::fprintf(stderr, "cloud_sync_worker: %s\n", code);
  const std::string json = std::string("{\"ok\":false,\"error\":\"") +
                           code + "\"}";
  return WriteResult(path, json) ? exitCode : 5;
}

bool ReadJsonFile(const wchar_t* path, uint32_t limit, std::string& value) {
  HANDLE input = CreateFileW(path, GENERIC_READ,
                             FILE_SHARE_READ | FILE_SHARE_DELETE, nullptr,
                             OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (input == INVALID_HANDLE_VALUE) return false;
  LARGE_INTEGER size{};
  bool ok = GetFileSizeEx(input, &size) && size.QuadPart > 0 &&
            size.QuadPart <= limit;
  if (ok) {
    value.resize(static_cast<size_t>(size.QuadPart));
    DWORD read = 0;
    ok = ReadFile(input, value.data(), static_cast<DWORD>(value.size()), &read,
                   nullptr) && read == value.size();
  }
  CloseHandle(input);
  return ok && value.find('\0') == std::string::npos &&
      MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, value.data(),
                          static_cast<int>(value.size()), nullptr, 0) != 0;
}

HMODULE LoadPlugin(const wchar_t* path) {
  SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
  return LoadLibraryExW(path, nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR |
                                        LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
}

// MSVC argv quoting, including embedded quotes and trailing backslashes.
std::wstring QuoteArgument(const std::filesystem::path& path) {
  std::wstring quoted = L"\"";
  size_t slashes = 0;
  for (const auto character : path.native()) {
    if (character == L'\\') {
      ++slashes;
    } else {
      quoted.append(slashes * (character == L'"' ? 2 : 1), L'\\');
      slashes = 0;
      if (character == L'"') quoted += L'\\';
      quoted += character;
    }
  }
  quoted.append(slashes * 2, L'\\');
  return quoted + L'"';
}

struct HelperProcess {
  HANDLE process = nullptr;
  HANDLE job = nullptr;

  void Close() {
    if (process && WaitForSingleObject(process, 0) != WAIT_OBJECT_0) {
      if (!job || !TerminateJobObject(job, ERROR_CANCELLED))
        TerminateProcess(process, ERROR_CANCELLED);
    }
    if (job) CloseHandle(job);
    job = nullptr;
    if (process) {
      WaitForSingleObject(process, 1000);
      CloseHandle(process);
      process = nullptr;
    }
  }
  ~HelperProcess() { Close(); }
};

struct ProcessAttributes {
  LPPROC_THREAD_ATTRIBUTE_LIST value = nullptr;

  bool Initialize(HANDLE* job) {
    SIZE_T bytes = 0;
    InitializeProcThreadAttributeList(nullptr, 1, 0, &bytes);
    value = static_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(
        HeapAlloc(GetProcessHeap(), 0, bytes));
    if (!value) return false;
    if (!InitializeProcThreadAttributeList(value, 1, 0, &bytes)) {
      HeapFree(GetProcessHeap(), 0, value);
      value = nullptr;
      return false;
    }
    return UpdateProcThreadAttribute(value, 0, PROC_THREAD_ATTRIBUTE_JOB_LIST,
        job, sizeof(*job), nullptr, nullptr) != FALSE;
  }

  ~ProcessAttributes() {
    if (value) {
      DeleteProcThreadAttributeList(value);
      HeapFree(GetProcessHeap(), 0, value);
    }
  }
};

int Manage760(wchar_t** argv) {
  const wchar_t* steamPath = argv[2];
  const wchar_t* helperPath = argv[3];
  const wchar_t* requestFile = argv[4];
  const wchar_t* resultFile = argv[5];
  if (!Absolute(steamPath) || !Absolute(helperPath) ||
      !Absolute(requestFile) || !Absolute(resultFile)) return 2;
  const auto requestPath = std::filesystem::path(requestFile).lexically_normal();
  const auto resultPath = std::filesystem::path(resultFile).lexically_normal();
  std::error_code error;
  if (_wcsicmp(requestPath.c_str(), resultPath.c_str()) == 0 ||
      std::filesystem::equivalent(requestPath, resultPath, error)) return 2;

  std::string request;
  if (!ReadJsonFile(requestFile, kMaxRequestBytes, request))
    return Fail(resultFile, "invalid_request_file", 2);
  const int steamState = SteamState();
  if (steamState != 1)
    return Fail(resultFile, steamState < 0 ? "steam_process_query_failed" :
                                              "steam_not_running", 6);
  const std::filesystem::path helper(helperPath);
  if (!std::filesystem::is_regular_file(helper, error))
    return Fail(resultFile, "steam760_start_failed", 7);
  // A helper that exits without writing must never expose a previous result.
  if (!WriteResult(resultFile, "")) return 5;

  HelperProcess child;
  child.job = CreateJobObjectW(nullptr, nullptr);
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits{};
  limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  if (!child.job || !SetInformationJobObject(child.job,
      JobObjectExtendedLimitInformation, &limits, sizeof(limits)))
    return Fail(resultFile, "steam760_start_failed", 7);
  std::wstring command = QuoteArgument(helper) + L" --steam-path " +
      QuoteArgument(steamPath) + L" --request-file " + QuoteArgument(requestFile) +
      L" --result-file " + QuoteArgument(resultFile);
  ProcessAttributes attributes;
  if (!attributes.Initialize(&child.job))
    return Fail(resultFile, "steam760_start_failed", 7);
  STARTUPINFOEXW startup{};
  startup.StartupInfo.cb = sizeof(startup);
  startup.lpAttributeList = attributes.value;
  PROCESS_INFORMATION process{};
  // Windows attaches the child to this Job atomically at creation. Even if
  // Flutter cancels this worker before CreateProcessW returns, no child escapes.
  if (!CreateProcessW(helperPath, command.data(), nullptr, nullptr, FALSE,
      CREATE_NO_WINDOW | CREATE_SUSPENDED | EXTENDED_STARTUPINFO_PRESENT,
      nullptr, helper.parent_path().c_str(), &startup.StartupInfo, &process))
    return Fail(resultFile, "steam760_start_failed", 7);
  child.process = process.hProcess;
  const auto resumed = ResumeThread(process.hThread);
  CloseHandle(process.hThread);
  if (resumed == static_cast<DWORD>(-1))
    return Fail(resultFile, "steam760_start_failed", 7);

  const auto waited = WaitForSingleObject(child.process, kHelperTimeoutMs);
  DWORD code = 0;
  const bool completed = waited == WAIT_OBJECT_0 && GetExitCodeProcess(child.process, &code);
  // Stop descendants before publishing an error or reading their result file.
  child.Close();
  if (waited == WAIT_TIMEOUT) return Fail(resultFile, "steam760_timeout", 9);
  if (!completed || code)
    return Fail(resultFile, "helper_failed", 8);
  std::string result;
  if (!ReadJsonFile(resultFile, kMaxResultBytes, result))
    return Fail(resultFile, "steam760_invalid_result", 8);
  return 0;
}

int Sync(int argc, wchar_t** argv) {
  if (argc != 6 || SteamState() != 0) return 2;
  for (int i : {3, 4}) {
    wchar_t* end = nullptr;
    const unsigned long long value = _wcstoui64(argv[i], &end, 10);
    if (end == argv[i] || *end != L'\0' || value == 0 ||
        value > 0xffffffffULL) return 2;
  }
  if (!Absolute(argv[1])) return 2;
  const auto module = LoadPlugin(argv[1]);
  if (!module) return 3;
  const auto run = reinterpret_cast<CliMain>(
      GetProcAddress(module, "CloudRedirect_CliMain"));
  if (!run) return 4;
  std::vector<std::string> args{"cloud_sync_worker", "--cli", "sync-remote-app",
                              Utf8(argv[2]), Utf8(argv[3]), Utf8(argv[4]),
                              Utf8(argv[5])};
  std::vector<char*> pointers;
  for (auto& value : args) pointers.push_back(value.data());
  return run(static_cast<int>(pointers.size()), pointers.data());
}

bool ReadOnlyCommand(const wchar_t* command) {
  for (const wchar_t* name : {L"auth-status", L"list-remote-apps",
                             L"list-remote-app-ids", L"list-remote-app-files",
                             L"list-blobs", L"download-blob", L"list-all-stats",
                             L"scan-all"}) {
    if (std::wcscmp(command, name) == 0) return true;
  }
  return false;
}

bool ProviderSessionCommand(const wchar_t* command) {
  // The selected provider validates its own session requirements. File access
  // through this generic bridge can require Steam to be running.
  return std::wcscmp(command, L"provider-info") == 0 ||
         std::wcscmp(command, L"provider-quota") == 0 ||
         std::wcscmp(command, L"provider-files") == 0;
}

int RunCli(int argc, wchar_t** argv) {
  const wchar_t* library = argv[2];
  const wchar_t* resultFile = argv[3];
  if (!Absolute(library) || !Absolute(resultFile)) return 2;
  if (!ReadOnlyCommand(argv[4]) && !ProviderSessionCommand(argv[4]) &&
      SteamState() != 0)
    return Fail(resultFile, "steam_must_be_closed", 6);
  // Redirect before loading the DLL: a release plugin has its own CRT in a
  // Debug worker, and initializes stdout from the process handle on load.
  // Native CLI commands own this stream: one JSON object or migrate JSONL.
  // stderr remains the diagnostics channel consumed by Flutter.
  HANDLE output = CreateFileW(resultFile, GENERIC_WRITE, FILE_SHARE_READ, nullptr,
                              CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (output == INVALID_HANDLE_VALUE) return 5;
  const int descriptor = _open_osfhandle(reinterpret_cast<intptr_t>(output),
                                        _O_WRONLY | _O_BINARY);
  if (descriptor == -1) {
    CloseHandle(output);
    return 5;
  }
  if (!SetStdHandle(STD_OUTPUT_HANDLE, output) ||
      _dup2(descriptor, _fileno(stdout)) != 0) {
    _close(descriptor);
    return 5;
  }
  _close(descriptor);
  // _dup2 owns a duplicate handle; retain it as the process standard handle.
  SetStdHandle(STD_OUTPUT_HANDLE,
                reinterpret_cast<HANDLE>(_get_osfhandle(_fileno(stdout))));
  const auto module = LoadPlugin(library);
  if (!module) {
    std::fclose(stdout);
    return Fail(resultFile, "plugin_load_failed", 3);
  }
  const auto run = reinterpret_cast<CliMain>(
      GetProcAddress(module, "CloudRedirect_CliMain"));
  if (!run) {
    std::fclose(stdout);
    return Fail(resultFile, "plugin_cli_unavailable", 4);
  }
  std::vector<std::string> args{"cloud_sync_worker", "--cli"};
  for (int index = 4; index < argc; ++index) args.push_back(Utf8(argv[index]));
  std::vector<char*> pointers;
  for (auto& value : args) pointers.push_back(value.data());
  const int status = run(static_cast<int>(pointers.size()), pointers.data());
  std::fflush(stdout);
  return status;
}

}  // namespace

int wmain(int argc, wchar_t** argv) {
  SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX |
               SEM_NOOPENFILEERRORBOX);
  if (argc == 6 && std::wcscmp(argv[1], L"--steam760") == 0)
    return Manage760(argv);
  if (argc >= 5 && std::wcscmp(argv[1], L"--cli") == 0)
    return RunCli(argc, argv);
  return Sync(argc, argv);
}
