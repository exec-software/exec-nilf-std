@pragma once
module nil.std.process

import nil.std.core

pub struct ProcessResult
    pub stdout: text
    pub stderr: text
    pub exit_code: i32
    pub signal: i32
    pub timed_out: bool
    pub cancelled: bool
    pub output_limited: bool
end struct

pub struct ProcessOutput
    pub stdout: text
    pub stderr: text
    pub stdout_next: i64
    pub stderr_next: i64
    pub finished: bool
    pub drained: bool
end struct

pub struct TerminalOutput
    pub data: text
    pub start: i64
    pub next: i64
    pub finished: bool
    pub drained: bool
    pub exit_code: i32
    pub signal: i32
    pub cancelled: bool
end struct

pub struct BackgroundProcess
    pub job: i64
    pub pid: i64
end struct

pub struct DetachedLaunch
    pub handle: i64
    pub pid: i64
end struct

pub struct DetachedStartup
    pub running: bool
    pub exit_code: i32
    pub signal: i32
    pub cancelled: bool
end struct

pub struct BackgroundOutput
    pub data: text
    pub start: i64
    pub next: i64
    pub finished: bool
    pub drained: bool
    pub exit_code: i32
    pub signal: i32
    pub cancelled: bool
end struct

# Launch a trusted absolute executable directly. The runtime supplies argv[0].
# The working directory identity comes from nil.std.io.inspect_rooted_directory.
# Linux with glibc 2.34+; see the process execution contract for limits and scope.
@intrinsic("process.start_verified")
pub fn start_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                      input: text, timeout_ms: i64, capture_bytes: i64) -> Result<i64, text>

# As start_verified, with a second separately verified directory retained as
# child file descriptor 3. The child may use /proc/self/fd/3 on Linux.
@intrinsic("process.start_with_directory_verified")
pub fn start_with_directory_verified(root: text, root_identity: text, directory: text, directory_identity: text,
                                     executable: text, arguments: array<text>, input: text,
                                     timeout_ms: i64, capture_bytes: i64) -> Result<i64, text>

# Launch with a writable stdin pipe and independent stdout and stderr streams.
@intrinsic("process.start_duplex_verified")
pub fn start_duplex_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                             timeout_ms: i64, capture_bytes: i64) -> Result<i64, text>

# As start_duplex_verified, but launch with precisely the supplied NAME=VALUE
# bindings. An empty array supplies an empty environment.
@intrinsic("process.start_duplex_environment_verified")
pub fn start_duplex_environment_verified(root: text, root_identity: text, executable: text,
                                         arguments: array<text>, environment: array<text>,
                                         timeout_ms: i64, capture_bytes: i64) -> Result<i64, text>

# Supervise a long-lived process group with EOF on stdin, no terminal, and a
# bounded rolling history shared by stdout and stderr. No automatic timeout.
@intrinsic("process.start_background_verified")
pub fn start_background_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                                 history_bytes: i64) -> Result<BackgroundProcess, text>

# Check whether the live background or streaming terminal leader owns a
# listening socket on 127.0.0.1.
# Uses Linux procfs and pidfds. It does not query or signal a caller-supplied PID.
@intrinsic("process.owns_ipv4_loopback_listener")
pub fn owns_ipv4_loopback_listener(job: i64, port: i64) -> Result<bool, text>

pub struct OwnedLoopbackProcess
    generation: text
    executable: text
    executable_identity: text
    arguments: text
    listener: text
end struct

# Inspect a same-UID Linux process paired with one exclusive 127.0.0.1 listener.
# Arguments are bounded, NUL-separated UTF-8, including argv[0] and the
# trailing separator. The process, executable and listener identities are
# observations for later comparison. This grants no process handle or control.
@intrinsic("process.inspect_owned_ipv4_loopback_listener")
pub fn inspect_owned_ipv4_loopback_listener(pid: i64, port: i64) -> Result<OwnedLoopbackProcess, text>

# Launch an independent session with all three standard streams on /dev/null.
# A missing launch or bad arguments fail immediately. The process can outlive
# the VM. An omitted environment name ending in '*' matches by prefix.
@intrinsic("process.start_detached_verified")
pub fn start_detached_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                               omit_environment: array<text>, startup_ms: i64) -> Result<i64, text>

# None while startup is pending, Some(true) on exit zero or a process that
# survives the startup window, and Some(false) after early failure.
# The handle is consumed on a Some result. Abandoning it never stops the child.
@intrinsic("process.poll_detached")
pub fn poll_detached(startup_handle: i64) -> Result<Option<bool>, text>

# Launch from a verified directory, with an explicit NAME=VALUE environment.
# stdin is /dev/null. Both output streams share a new private 0600 log with
# one relative filename under the separately verified owner-only directory.
@intrinsic("process.start_logged_detached_verified")
pub fn start_logged_detached_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                                      environment: array<text>, log_root: text, log_identity: text,
                                      log_name: text, watch_ms: i64) -> Result<DetachedLaunch, text>

# Observe within a 250–60000 ms startup window. Some consumes the handle.
# A running result transfers ownership and the process can outlive the VM.
# An unclaimed launch is terminated on VM shutdown or lease expiry.
@intrinsic("process.poll_logged_detached")
pub fn poll_logged_detached(handle: i64) -> Result<Option<DetachedStartup>, text>

# Cancel an unclaimed launch, returning 1 on admission and 0 if already
# requested or settled. Poll to collect the resulting terminal observation.
@intrinsic("process.cancel_logged_detached")
pub fn cancel_logged_detached(handle: i64) -> Result<i64, text>

# Queue the entire input without blocking. Returns the queued byte count.
@intrinsic("process.write_input")
pub fn write_input(job: i64, input: text) -> Result<i64, text>

# Send EOF after queued input drains. Returns 1 on the first request or 0
# if stdin has already been closed or a close was requested.
@intrinsic("process.close_input")
pub fn close_input(job: i64) -> Result<i64, text>

# Launch with a controlling interactive terminal. stdout and stderr share
# the terminal's output stream, captured in the result's stdout field.
@intrinsic("process.start_terminal_verified")
pub fn start_terminal_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                               columns: i64, rows: i64, timeout_ms: i64, capture_bytes: i64) -> Result<i64, text>

# Launch a terminal with bounded rolling history and no elapsed deadline.
@intrinsic("process.start_streaming_terminal_verified")
pub fn start_streaming_terminal_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                                         columns: i64, rows: i64, history_bytes: i64) -> Result<i64, text>

# Use only the supplied NAME=VALUE entries plus the standard terminal variables.
# This terminal retains bounded rolling history and enforces a finite timeout.
@intrinsic("process.start_streaming_terminal_environment_verified")
pub fn start_streaming_terminal_environment_verified(root: text, root_identity: text, executable: text, arguments: array<text>,
                                                     environment: array<text>, columns: i64, rows: i64,
                                                     timeout_ms: i64, history_bytes: i64) -> Result<i64, text>

# Queue all input bytes without waiting for the terminal. Returns the newly
# queued byte count. Input rejected by the queue limit is left unqueued.
@intrinsic("process.write_terminal")
pub fn write_terminal(job: i64, input: text) -> Result<i64, text>

# Queue a terminal resize. A subsequent resize can replace it before delivery.
@intrinsic("process.resize_terminal")
pub fn resize_terminal(job: i64, columns: i64, rows: i64) -> Result<i64, text>

# Read complete UTF-8 scalars from the retained output without waiting or
# consuming the job. Start at byte offsets 0 and resume with the returned offsets.
@intrinsic("process.read_output")
pub fn read_output(job: i64, stdout_offset: i64, stderr_offset: i64,
                   max_bytes: i64) -> Result<ProcessOutput, text>

# `start` and `next` are absolute raw byte cursors. If older output was
# discarded, `start` may exceed `offset`. Read retained text before poll.
@intrinsic("process.read_streaming_terminal")
pub fn read_streaming_terminal(job: i64, offset: i64, max_bytes: i64) -> Result<TerminalOutput, text>

# Read rolling background logs with the same raw byte cursor and bounds as
# read_streaming_terminal. Poll or cancel the verified job by its job handle.
@intrinsic("process.read_background")
pub fn read_background(job: i64, offset: i64, max_bytes: i64) -> Result<BackgroundOutput, text>

# Read completion without waiting. A terminal result consumes the handle.
@intrinsic("process.poll")
pub fn poll(job: i64) -> Result<Option<ProcessResult>, text>

# Request termination without waiting. Returns 1 on the first request and
# 0 when it was already requested or no process remains. Poll for completion.
@intrinsic("process.cancel")
pub fn cancel(job: i64) -> Result<i64, text>

# Request immediate termination of the owned streaming terminal session.
# Poll the same job for actual exit. This operation never accepts a PID.
@intrinsic("process.force_close_streaming_terminal")
pub fn force_close_streaming_terminal(job: i64) -> Result<i64, text>
