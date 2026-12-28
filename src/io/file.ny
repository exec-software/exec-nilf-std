@schema
@pragma once
module nil.std.io

import nil.std.core
import nil.std.io.stream


# =============================================================================
# File Operations
# =============================================================================

# Check if a file exists
@intrinsic("file.exists")
pub fn exists(path: text) -> bool
end fn

# On Linux, report whether a regular file is executable by the current process.
# Follows symlinks for installed tool discovery. Empty, NUL-containing, missing,
# and inaccessible paths answer false, as do calls on unsupported hosts.
# This is a metadata check and does not pin the file for later execution.
@intrinsic("file.is_executable")
pub fn is_executable(path: text) -> bool
end fn

# Compare the identity of two existing regular files, following symlinks.
# Errors, invalid paths and other file types return false. This is a metadata
# comparison and does not authorize either path or pin it for later access.
@intrinsic("file.same_regular_file")
pub fn same_regular_file(left: text, right: text) -> bool
end fn

# Read entire file contents as text
@intrinsic("file.read_text")
pub fn read_text(path: text) -> Result<text, text>

# Read entire file contents as bytes
@intrinsic("file.read_bytes")
pub fn read_bytes(path: text) -> Result<array<u8>, text>

# Read one bounded, regular file without following its final path component.
# The runtime checks the caller-provided limit before allocating, rejects
# special files and observed input changes, and does not include the path in
# errors. The hard runtime ceiling is 512 MiB. On POSIX this opens once with
# required no-follow, nonblocking, and close-on-exec flags, then performs its
# checks and read through that descriptor. Windows rejects reparse points but
# cannot provide the same parent-directory descriptor guarantee. Parent-
# directory symlinks are outside this API's containment contract everywhere.
# Filenames must be non-empty, NUL-free, strict UTF-8. No Unicode normalization
# is performed; malformed encodings fail before filesystem access on all hosts.
@intrinsic("file.read_regular_bytes")
pub fn read_regular_bytes(path: text, maximum_bytes: i64) -> Result<array<u8>, text>

# Read through EOF with a byte ceiling when a generated regular file (such as a
# Linux procfs entry) has no reliable size. Returns an error if EOF falls past
# maximum_bytes. Does not follow the final component or accept special files,
# and does not promise that a changing file was a stable snapshot. Interpreter
# support on POSIX.
@intrinsic("file.read_regular_stream")
pub fn read_regular_stream(path: text, maximum_bytes: i64) -> Result<array<u8>, text>

# Read a singly linked regular file through a verified Linux root without
# using its reported size. No pathname component is followed through a link.
# After EOF, the original root, parent and file must still be named. This
# is a bounded read of dynamic contents, with no stable revision promise.
@intrinsic("file.read_verified_rooted_stream")
pub fn read_verified_rooted_stream(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<array<u8>, text>


# List UTF-8 names of directory entries, including symbolic links. Results are
# sorted by name and a limit violation returns an error without a partial list.
# The directory path can follow links. The entries are never opened. Use the
# rooted directory APIs when the directory itself must be admitted and pinned.
# Interpreter support on POSIX.
@intrinsic("file.directory_names")
pub fn directory_names_bounded(path: text, maximum_entries: i64) -> Result<array<text>, text>

# Read the UTF-8 text stored in a symbolic link without opening its target.
# Relative targets remain relative, and the link's parent path can follow
# links. Targets larger than 4096 bytes or containing malformed UTF-8 fail.
# Interpreter support on POSIX.
@intrinsic("file.read_symbolic_link")
pub fn read_symbolic_link(path: text) -> Result<text, text>

# Space on the filesystem containing a path. Free includes reserved capacity;
# available counts bytes ordinary unprivileged allocations can use.
pub struct FilesystemSpace
    total_bytes: i64
    free_bytes: i64
    available_bytes: i64
end struct

# Interpreter support on POSIX through statvfs. The path may name any existing
# kind of entry and follows symlinks. Relative paths use the current directory.
# A path must be strict UTF-8, 1..4096 bytes, and contain no NUL. Unavailable or
# inconsistent results and totals beyond the signed 64-bit range are errors.
@intrinsic("file.filesystem_space")
pub fn filesystem_space(path: text) -> Result<FilesystemSpace, text>

# The exact bytes read, their descriptor-observed modification time in Unix
# milliseconds, and lowercase SHA-256 of those returned bytes. Binary content
# remains an array on every execution route; no text encoding is assumed.
pub struct FileSnapshot
    content: array<u8>
    modified_ms: i64
    sha256: text
end struct

# Read a bounded regular file below a trusted root directory. The relative
# path uses strict UTF-8 slash-separated components; empty, dot, dot-dot,
# absolute, backslash, colon and NUL spellings are rejected. Every descendant
# component is opened relative to an already-open directory without following
# symlinks or Windows reparse points. The final handle supplies the bytes and
# metadata, with observed changes checked before returning. maximum_bytes is
# 0..512 MiB; zero admits an empty file. Errors contain no caller path values.
# This is a directory-handle containment boundary, not protection against
# privileged mount changes, hard links placed in the root, or all concurrent
# writes. sha256 always describes content, rather than a size/timestamp key.
@intrinsic("file.read_rooted_snapshot")
pub fn read_rooted_snapshot(root: text, relative: text, maximum_bytes: i64) -> Result<FileSnapshot, text>

# Linux interpreter workspace admission and rooted operations.
pub struct RootedDirectory
    path: text
    identity: text
end struct

pub struct RootedDirectoryEntry
    name: text
    kind: text
    size: i64
    modified_ms: i64
end struct

pub struct WorkspaceTreeFile
    path: text
    content: text
end struct

# Open an absolute root and report its physical pathname and device/inode.
@intrinsic("file.inspect_rooted_directory")
pub fn inspect_rooted_directory(root: text) -> Result<RootedDirectory, text>

# Admit an existing relative directory from an exact rooted descriptor without
# following symlinks in any relative path component. The result can be used as
# the root and identity for a subsequent verified operation. Linux accepts
# colons in these directory names, such as PCI addresses in sysfs.
@intrinsic("file.inspect_verified_rooted_directory")
pub fn inspect_verified_rooted_directory(root: text, root_identity: text, relative: text) -> Result<RootedDirectory, text>

# Empty relative selects the root. Returns file/directory entries sorted by
# name. A limit violation fails rather than returning an incomplete listing.
@intrinsic("file.list_rooted_directory")
pub fn list_rooted_directory(root: text, relative: text, maximum_entries: i64) -> Result<array<RootedDirectoryEntry>, text>

# Verified versions check the admission identity on the actual root descriptor.
@intrinsic("file.list_verified_rooted_directory")
pub fn list_verified_rooted_directory(root: text, root_identity: text, relative: text, maximum_entries: i64) -> Result<array<RootedDirectoryEntry>, text>

pub struct RootedFileMatches
    paths: array<text>
    truncated: bool
end struct

# Discover singly linked, regular relative paths beneath an admitted Linux root.
# Within one path component, * matches zero or more UTF-16 units and ? matches
# one; a complete **/ component permits zero or more directory components.
# Other characters are literal. Ignore-case uses simple Unicode uppercasing
# through the Linux C.UTF-8 locale when available, with ASCII fallback.
# Optional exact-name lists skip directories or admit otherwise hidden names.
# Names can be up to 255 bytes, with up to 128 names per list.
# Caps: 512 pattern bytes, 64 directory levels, 1,000 matches and 100,000
# inspected directory entries. Truncated also covers a limited match budget
# or an unreadable eligible subdirectory. Returned paths sort by UTF-8 bytes.
@intrinsic("file.discover_verified_rooted_files")
pub fn discover_verified_rooted_files(root: text, root_identity: text, pattern: text,
    skip_directories: array<text>, visible_hidden: array<text>, ignore_case: bool, match_basename: bool,
    maximum_matches: i64, maximum_entries: i64) -> Result<RootedFileMatches, text>

pub struct RootedTextMatch
    path: text
    line: i64
    excerpt: text
end struct

pub struct RootedTextMatches
    matches: array<RootedTextMatch>
    truncated: bool
end struct

# Search NUL-free UTF-8 regular files up to 1 MiB below a verified directory.
# The query follows NIL's bounded byte-pattern profile. Case-insensitive
# matching folds ASCII. Lines are one-based, with trimmed UTF-8 excerpts.
# Empty relative selects the root; returned paths are always root-relative.
# The scan reports limits or unreadable entries via truncated. Linux interpreter.
@intrinsic("file.search_verified_rooted_text")
pub fn search_verified_rooted_text(root: text, root_identity: text, relative: text, query: text,
    skip_directories: array<text>, visible_hidden: array<text>, ignore_ascii_case: bool,
    maximum_matches: i64, maximum_entries: i64) -> Result<RootedTextMatches, text>

# Return "file", "directory", or "missing" for an admitted relative path.
# A missing component is allowed, while symlinks and other unsafe entries fail.
@intrinsic("file.probe_verified_rooted_path")
pub fn probe_verified_rooted_path(root: text, root_identity: text, relative: text) -> Result<text, text>

# Inspect an ordinary file or directory from a verified root without reading
# contents. Empty selects the root. Missing paths, links, and special entries
# fail. Directory sizes are the host's descriptor-observed metadata.
@intrinsic("file.stat_verified_rooted_path")
pub fn stat_verified_rooted_path(root: text, root_identity: text, relative: text) -> Result<RootedDirectoryEntry, text>

# Inspect a Linux character device's decimal major:minor identity. The
# device itself is never opened. The verified path rejects symbolic links.
@intrinsic("file.stat_verified_rooted_character_device")
pub fn stat_verified_rooted_character_device(root: text, root_identity: text, relative: text) -> Result<text, text>

# Verify effective read/write permission on one rooted Linux regular file or
# character device with a metadata descriptor. No file data is read or
# written. A character device reports its major:minor in device.
pub struct RootedEntryAccess
    kind: text
    identity: text
    device: text
end struct

@intrinsic("file.inspect_verified_rooted_read_write")
pub fn inspect_verified_rooted_read_write(root: text, root_identity: text, relative: text) -> Result<RootedEntryAccess, text>

@intrinsic("file.read_verified_rooted_snapshot")
pub fn read_verified_rooted_snapshot(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<FileSnapshot, text>

# Read a singly linked regular file under the verified root and check its
# owner against the interpreter UID. Group or other write access is refused.
@intrinsic("file.read_owned_rooted_snapshot")
pub fn read_owned_rooted_snapshot(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<FileSnapshot, text>

pub struct FileSnapshotWithPermissions
    content: array<u8>
    modified_ms: i64
    sha256: text
    permissions: i64
end struct

# Return the Linux permission bits (mode & 07777) observed on the same opened
# file descriptor as the contents. Other rooted snapshot APIs are unchanged.
@intrinsic("file.read_verified_rooted_snapshot_with_permissions")
pub fn read_verified_rooted_snapshot_with_permissions(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<FileSnapshotWithPermissions, text>

# Compare current SHA-256 and publish replacement bytes from a staging file
# in the same directory. Success returns the replacement's lowercase SHA-256.
@intrinsic("file.replace_rooted_snapshot")
pub fn replace_rooted_snapshot(root: text, relative: text, expected_sha256: text, content: array<u8>, maximum_bytes: i64) -> Result<text, text>

@intrinsic("file.replace_verified_rooted_snapshot")
pub fn replace_verified_rooted_snapshot(root: text, root_identity: text, relative: text, expected_sha256: text, content: array<u8>, maximum_bytes: i64) -> Result<text, text>

pub struct VersionedFileSnapshot
    content: array<u8>
    modified_ms: i64
    sha256: text
    revision: text
end struct

# Read a verified rooted snapshot plus an opaque revision of the opened
# path, parent and file. A same-byte replacement or metadata change can
# invalidate the revision. This opens no persistent handle.
@intrinsic("file.read_versioned_rooted_snapshot")
pub fn read_versioned_rooted_snapshot(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<VersionedFileSnapshot, text>

# Replace a verified rooted file only if both the captured path revision
# and content SHA-256 match. The cooperative lock and final anchored
# checks share the regular atomic replacement implementation. POSIX has
# no conditional rename, so noncooperating writers can still race the final
# check. A durability-uncertain error means the bytes may have published.
# These versioned operations require the Linux interpreter.
@intrinsic("file.replace_versioned_rooted_snapshot")
pub fn replace_versioned_rooted_snapshot(root: text, root_identity: text, relative: text, expected_sha256: text, expected_revision: text, content: array<u8>, maximum_bytes: i64) -> Result<text, text>

# Replace an exact, singly linked 0600 file under same-user directories with
# no group or other write access. Return the revision of the staged inode
# only after it is durably published and still reachable at that path. If
# publication is uncertain, an error can mean replacement already occurred.
# Linux interpreter only. The normal POSIX conditional-rename limit applies.
@intrinsic("file.replace_versioned_owned_rooted_file")
pub fn replace_versioned_owned_rooted_file(root: text, root_identity: text, relative: text, expected_sha256: text, expected_revision: text, content: array<u8>, maximum_bytes: i64) -> Result<text, text>

# Capture a missing destination and its nearest existing directory under a
# verified root without creating anything. Links and non-directories are
# rejected. A missing path can include new parent directories.
@intrinsic("file.capture_rooted_missing_revision")
pub fn capture_rooted_missing_revision(root: text, root_identity: text, relative: text) -> Result<text, text>

# Create a private file only while the captured absence and ancestor still
# match. A new subtree is staged and published as a unit. The publication
# never replaces an existing entry. A durability-uncertain error means the
# file may have published. Up to 16 MiB, Linux interpreter only.
@intrinsic("file.create_versioned_rooted_file")
pub fn create_versioned_rooted_file(root: text, root_identity: text, relative: text, revision: text, content: array<u8>, maximum_bytes: i64) -> Result<bool, text>

# Capture the missing path revision only under same-user directories with no
# group or other write access. Missing descendant directories are allowed.
@intrinsic("file.capture_owned_rooted_missing_revision")
pub fn capture_owned_rooted_missing_revision(root: text, root_identity: text, relative: text) -> Result<text, text>

# Durably publish a new private file at an exact captured missing path under
# same-user directories with no group or other write access. Missing parents
# are created owner-only. Return the versioned revision from the inode that
# was published after checking that the requested bytes occupy the destination.
# On an uncertain sync or post-publication verification failure, the destination
# may already exist. A successful observation does not reserve its name.
# Up to 16 MiB, Linux interpreter only.
@intrinsic("file.create_versioned_owned_rooted_file")
pub fn create_versioned_owned_rooted_file(root: text, root_identity: text, relative: text, revision: text, content: array<u8>, maximum_bytes: i64) -> Result<text, text>

# Unlink an existing singly linked, same-user regular file below a verified
# root. The file and rooted directories must disallow group and other writes.
# Verify the existing revision and SHA-256, then check the same inode and
# content again after moving it into a private stage. Return the missing path
# revision only after syncing the parent and observing the path absent.
# Err may follow an unlink if sync or the absence check fails. An observed
# replacement is preserved, possibly in the named recovery directory if it
# cannot be restored without overwriting another entry. The advisory lock
# coordinates cooperating callers. POSIX offers no atomic compare-and-unlink
# against same-user callers that ignore it. The observation does not reserve
# the absent path.
# Up to 16 MiB, Linux interpreter only.
@intrinsic("file.unlink_versioned_owned_rooted_file")
pub fn unlink_versioned_owned_rooted_file(root: text, root_identity: text, relative: text, expected_sha256: text, expected_revision: text, maximum_bytes: i64) -> Result<text, text>

# Atomically publish bytes as a new regular file inside an admitted root. A
# pre-existing destination is never overwritten. Missing parent directories
# are created only when create_parents is true. New files are owner-only.
@intrinsic("file.create_verified_rooted_file")
pub fn create_verified_rooted_file(root: text, root_identity: text, relative: text, content: array<u8>, create_parents: bool) -> Result<bool, text>

# Open or resume a binary staging file in an existing, private directory below
# a verified root. The partial and final relative paths must be different
# siblings. The partial is a regular 0600 file, owned by the effective user and
# singly linked. An exclusive advisory lock excludes other staged writers.
# Existing bytes stay in place. A new opaque, context-owned token starts with
# an empty hash. Rehash the partial before appending. The exact byte count and
# lowercase hex SHA-256 supplied here are checked before any publication.
# Linux interpreter only. Teardown closes outstanding tokens and retains
# partial files. The calling program owns the partial and final filenames.
# The parent should remain private and other writers must honor the lock.
@intrinsic("file.rooted_stage_open")
pub fn open_rooted_file_stage(root: text, root_identity: text, partial: text, destination: text, expected_bytes: i64, expected_sha256: text) -> Result<i64, text>

# Read the byte count of the pinned partial file. Reports observed namespace,
# ownership, size or timestamp changes instead of using a replacement file.
@intrinsic("file.rooted_stage_size")
pub fn rooted_file_stage_size(token: i64) -> Result<i64, text>

# Recheck and hash up to maximum_bytes existing bytes, starting just after the
# previously hashed prefix. Returns the cumulative hashed byte count. Pass a
# window between 1 byte and 1 MiB. The full digest is compared on publication.
@intrinsic("file.rooted_stage_verify")
pub fn verify_rooted_file_stage(token: i64, maximum_bytes: i64) -> Result<i64, text>

# Append up to 1 MiB at the exact current, already-hashed offset. Returns the
# new byte count. A failed host write may leave a shorter successful append.
# Query the size or close and reopen before retrying.
@intrinsic("file.rooted_stage_append")
pub fn append_rooted_file_stage(token: i64, offset: i64, content: array<u8>) -> Result<i64, text>

# Append the exact bytes of interpreter text, including NUL and non-UTF-8 bytes.
# This avoids materializing an array when an I/O source already returns binary
# text. The verified offset, 1 MiB chunk limit, and short-write rules are the
# same as append_rooted_file_stage.
@intrinsic("file.rooted_stage_append_text")
pub fn append_rooted_file_stage_text(token: i64, offset: i64, content: text) -> Result<i64, text>

# Truncate this staged file and reset its running hash. The destination and
# expected size and digest are unchanged.
@intrinsic("file.rooted_stage_reset")
pub fn reset_rooted_file_stage(token: i64) -> Result<bool, text>

# Check the full size and digest, then synchronize and atomically publish the
# file without replacing a destination. On success the token is consumed.
# An error before rename leaves it live. "Publication durability uncertain"
# means rename succeeded and the token was consumed, but syncing its directory
# failed. Check the destination before retrying.
@intrinsic("file.rooted_stage_publish")
pub fn publish_rooted_file_stage(token: i64) -> Result<bool, text>

# Consume the token. A graceful close synchronizes new bytes and retains the
# partial unless discard is true. Discard removes only the still-named staging
# inode and never publishes or touches the destination.
@intrinsic("file.rooted_stage_close")
pub fn close_rooted_file_stage(token: i64, discard: bool) -> Result<bool, text>

# Open an existing published file only for verification. The same root,
# private parent, regular 0600 file, ownership and single-link requirements
# apply. Its length must equal expected_bytes. The descriptor is read-only
# and holds a shared advisory lock. Use size and verify_rooted_file_stage to
# hash in bounded steps. Append, reset, publish and discard are unavailable on
# this token. On failure, close it with discard=false.
@intrinsic("file.rooted_stage_check_open")
pub fn open_rooted_file_check(root: text, root_identity: text, relative: text, expected_bytes: i64, expected_sha256: text) -> Result<i64, text>

# Open a singly linked regular file under an admitted publish root using its
# ordinary read permissions. Descendant lookups do not follow symbolic links.
# Linux interpreter only. Admission checks the exact size and holds a shared
# advisory lock. Observed replacement or modification invalidates the token.
# Verify the expected SHA-256 in bounded steps with verify_rooted_file_stage
# and finish_rooted_file_check, or copy to a private stage using the same size
# and checksum. The source token permits neither mutation nor alias publication.
@intrinsic("file.rooted_stage_artifact_check_open")
pub fn open_rooted_artifact_check(root: text, root_identity: text, relative: text, expected_bytes: i64, expected_sha256: text) -> Result<i64, text>

pub struct RootedOwnedFileWitness
    size_bytes: i64
    revision: text
    sha256: text
end struct

# Measure an ordinary, singly linked, owner-controlled local file without an
# expected digest. The verified root and every descendant directory must be
# same-owner and neither group nor other writable. No symlinks are followed.
# The read-only token supports checked windows and verify_rooted_file_stage,
# holds a shared advisory lock, and cannot write, delete or publish aliases.
@intrinsic("file.rooted_stage_owned_digest_open")
pub fn open_rooted_owned_file_digest(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<i64, text>

# Read the pinned size and generation without consuming the token. SHA-256
# is empty until verify_rooted_file_stage reaches the entire file. Any
# observed namespace or generation change invalidates the witness.
@intrinsic("file.rooted_stage_owned_witness")
pub fn rooted_owned_file_witness(token: i64) -> Result<RootedOwnedFileWitness, text>

# Open an owner-only 0400 or 0600, singly linked regular file in a private
# parent below the pinned root. This read-only reader measures its size at open, bounded by
# maximum_bytes. Use rooted_file_stage_size and read_rooted_file_check to read
# stable windows, and close_rooted_file_stage(token, false) to close it.
# The token holds a shared advisory lock. It authorizes no writes or verified
# links, and any observed file or namespace change invalidates further reads.
@intrinsic("file.rooted_stage_reader_open")
pub fn open_rooted_file_reader(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<i64, text>

# Explicitly pin a private regular file for removal with the same lookup,
# permission and byte limits as open_rooted_file_reader. Require a pinned root
# identity. Close the token with discard=false to cancel without removing it.
@intrinsic("file.rooted_stage_removal_open")
pub fn open_rooted_file_removal(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<i64, text>

# Consume an explicitly opened removal token and unlink its pinned file via
# a private staging directory. Observed file or namespace changes halt the
# operation. Unlink never recurses, follows links, or removes replacement files.
@intrinsic("file.rooted_stage_unlink_file")
pub fn unlink_rooted_file(token: i64) -> Result<bool, text>

# Open an owner-controlled regular file for read-only verification without requiring
# mode 0600. A nonempty link_relative must be a pinned symbolic link whose literal
# target is the canonical relative name of file_relative. The implementation
# opens the expected file under the pinned root, without following the link.
# Empty link_relative opens only file_relative. Directories must belong to the
# effective user and must not be writable by group or other. A change to this
# link or file invalidates the token. No operation on this token writes the file.
@intrinsic("file.rooted_stage_linked_check_open")
pub fn open_rooted_linked_file_check(root: text, root_identity: text, link_relative: text, file_relative: text, expected_bytes: i64, expected_sha256: text) -> Result<i64, text>

# Copy at most 1 MiB from a pinned read-only check to a writable stage at the
# stage's verified offset. The destination's digest covers the copied bytes and
# normal publication verifies the entire destination. Returns the new offset.
@intrinsic("file.rooted_stage_copy_check")
pub fn copy_rooted_file_check(source: i64, destination: i64, offset: i64, maximum_bytes: i64) -> Result<i64, text>

# Create an unnamed mode-0600 file in the final file's owner-controlled parent,
# creating missing parent directories with mode 0700 where needed.
# This requires a Linux filesystem that supports O_TMPFILE. No entry exists
# until the full size and digest have been verified at publication.
# Closing the token always discards its anonymous bytes.
@intrinsic("file.rooted_stage_anonymous_open")
pub fn open_rooted_anonymous_file_stage(root: text, root_identity: text, relative: text, expected_bytes: i64, expected_sha256: text) -> Result<i64, text>

# Create an unnamed mode-0600 stage with a byte ceiling instead of an expected
# length and digest. The rooted destination and its deepest existing parent
# are pinned at open. Missing owner directories are created as 0700 only
# after sealing, during publication. The destination must be on the stage's
# filesystem.
# Use append_rooted_file_stage with the exact current offset and chunks up to
# 1 MiB. An append beyond the ceiling writes nothing. After a short host write,
# use rooted_file_stage_size to recover the accepted offset, or close the token.
# Linux interpreter only, on a filesystem with O_TMPFILE support.
@intrinsic("file.rooted_stage_stream_open")
pub fn open_rooted_stream_stage(root: text, root_identity: text, relative: text, maximum_bytes: i64) -> Result<i64, text>

pub struct RootedStreamSeal
    size_bytes: i64
    sha256: text
end struct

# Synchronize the accumulated bytes and freeze appends. The file remains
# unnamed. The seal is repeatable and reports the accepted length and lowercase
# SHA-256, independently of any protocol-specific validation by the caller.
# Use publish_rooted_file_stage to create the captured destination exclusively.
# Closing an unpublished stream token (including at interpreter exit) discards
# it without touching the destination. As with other stages, an error stating
# "publication durability uncertain" means the destination may already exist
# and the token has been consumed.
@intrinsic("file.rooted_stage_stream_seal")
pub fn seal_rooted_stream_stage(token: i64) -> Result<RootedStreamSeal, text>

# Publish a canonical rooted symbolic link to the token's fully verified file.
# Accepts a checked regular file or an unnamed stage. When given an unnamed
# stage, the file is published before the link. Identical links are accepted.
# Existing entries are preserved, missing parent directories are created with
# mode 0700, and success consumes the token. An error
# after file publication may leave the complete file available without a link.
@intrinsic("file.rooted_stage_publish_link")
pub fn publish_rooted_file_link(token: i64, relative: text) -> Result<bool, text>

# Read at most 1 MiB from a pinned read-only file check or reader. Offsets are absolute.
# The last window may be short, and starting exactly at EOF returns no bytes.
# Reads observe the same pinned identity, size and timestamps without advancing
# the checksum. Use verify_rooted_file_stage and finish_rooted_file_check to
# confirm the entire file against the expected digest.
@intrinsic("file.rooted_stage_check_read")
pub fn read_rooted_file_check(token: i64, offset: i64, maximum_bytes: i64) -> Result<array<u8>, text>

# Read the same bounded window as raw text bytes, including embedded NUL.
# Use this for a protocol that already consumes raw text so a byte array does
# not have to cross the interpreter boundary for each window.
@intrinsic("file.rooted_stage_check_read_text")
pub fn read_rooted_file_text(token: i64, offset: i64, maximum_bytes: i64) -> Result<text, text>

# Recheck the complete digest of a read-only verification token and its
# pinned path identity without closing it. Use only after incremental
# verification has reached its expected size. The token retains its
# existing shared advisory lock and remains unusable for writes.
@intrinsic("file.rooted_stage_check_witness")
pub fn check_rooted_file_witness(token: i64) -> Result<bool, text>

# Confirm the pinned published file's complete expected size and SHA-256.
# Success consumes the check token. Failure leaves it live for closing.
@intrinsic("file.rooted_stage_check_finish")
pub fn finish_rooted_file_check(token: i64) -> Result<bool, text>

# Create an empty regular file or a directory in an admitted root.
@intrinsic("file.create_verified_rooted_entry")
pub fn create_verified_rooted_entry(root: text, root_identity: text, relative: text, kind: text, create_parents: bool) -> Result<RootedDirectoryEntry, text>

# Durably create a mode 0700 direct child and return its physical path and identity.
# Any existing destination is left untouched.
@intrinsic("file.create_verified_rooted_private_directory")
pub fn create_verified_rooted_private_directory(root: text, root_identity: text, child: text) -> Result<RootedDirectory, text>

# Publish a complete child directory of an admitted root without replacing an entry.
@intrinsic("file.create_verified_rooted_tree")
pub fn create_verified_rooted_tree(root: text, root_identity: text, destination: text, files: array<WorkspaceTreeFile>) -> Result<RootedDirectory, text>

# Move an entry inside the same admitted root without replacing a target.
@intrinsic("file.rename_verified_rooted_entry")
pub fn rename_verified_rooted_entry(root: text, root_identity: text, source: text, destination: text, create_parents: bool) -> Result<RootedDirectoryEntry, text>

# Remove a relative file or directory tree without following symlinks.
@intrinsic("file.remove_verified_rooted_entry")
pub fn remove_verified_rooted_entry(root: text, root_identity: text, relative: text) -> Result<bool, text>

# Remove only the exact session-owned mode 0700 directory identified by a
# rooted directory admission. Unlinked and replaced targets are refused.
@intrinsic("file.remove_owned_rooted_directory")
pub fn remove_owned_rooted_directory(root: text, root_identity: text, relative: text, directory_identity: text) -> Result<bool, text>

# Remove an exact mode-0700 direct child of a pinned root, using a separately
# reserved mode-0700 direct sibling. Persist both identities before calling.
# The caller may retry with the same identities after interruption, including
# while the target is detached inside the reserved directory. Replacements
# are preserved. Success removes the target and the empty stage durably.
@intrinsic("file.remove_owned_rooted_directory_resumable")
pub fn remove_owned_rooted_directory_resumable(root: text, root_identity: text, child: text, directory_identity: text,
    stage: text, stage_identity: text) -> Result<bool, text>

# Write text to a file (creates or overwrites)
@intrinsic("file.write_text")
pub fn write_text(path: text, content: text) -> Result<bool, text>

# Write bytes to a file (creates or overwrites)
@intrinsic("file.write_bytes")
pub fn write_bytes(path: text, content: array<u8>) -> Result<bool, text>

# Publish bytes from a same-directory staging file, so readers never observe a
# partial destination. With replace=false publication is an atomic no-clobber
# operation and rejects every existing entry, including dangling symlinks. With
# replace=true an existing destination observed during preflight must be a
# regular file; publication never follows the destination entry. A concurrent
# namespace change after preflight can replace what was inspected, so callers
# needing directory containment must control the parent directory. Errors never
# include path contents. POSIX uses descriptor-relative staging/publication and
# publishes a fresh private 0600 inode, including on replacement; prior mode,
# owner, ACLs, and extended attributes are not preserved. Windows uses
# CREATE_NEW plus MoveFileExW and the account's default DACL. Filenames are
# non-empty, NUL-free, strict UTF-8 without normalization, converted explicitly
# to wide Windows paths independently of the host process code page. Invalid
# encodings fail before staging. Windows namespace guarantees remain weaker.
# Staging cleanup is best effort: a rare host cleanup failure can leave
# a `.ny-write-*` orphan. Successful publication is visibility-atomic, not a
# promise of parent-directory durability across sudden power loss.
@intrinsic("file.write_bytes_atomic")
pub fn write_bytes_atomic(path: text, content: array<u8>, replace: bool) -> Result<bool, text>

# Durable publication on POSIX or positively identified Windows local NTFS:
# synchronize the same parent-directory handle used for publication.
# Windows stages with an effective-user owner-only ACL, flushes bytes, renames,
# closes the writer and flushes the held directory. Existing atomic-write semantics
# remain unchanged. A failure after publication is an uncertain outcome: the
# destination may already contain the new bytes. Stop and recover before retry.
# Unsupported filesystems/platforms return Error before staging. Parent ancestry
# must be trusted; this is not encryption or a filesystem/device guarantee.
@intrinsic("file.write_bytes_durable")
pub fn write_bytes_durable(path: text, content: array<u8>, replace: bool) -> Result<bool, text>

# Synchronize an existing directory on POSIX or Windows local NTFS, without
# following its final symlink/reparse point. Ancestors are trusted. Windows
# accepts a standalone '.' for cwd; otherwise its strict DOS path rules apply.
# Errors do not include the supplied path.
@intrinsic("file.sync_directory")
pub fn sync_directory(path: text) -> Result<bool, text>

# Acquire a nonblocking exclusive advisory lock. create=true exclusively creates
# a new private backing file: POSIX 0600 or Windows owner-only ACL. false opens
# an existing private, singly-linked regular file owned by the effective user.
# Windows locks byte zero, length one, with nonblocking LockFileEx; its handle
# is not inherited and pins the final entry against rename/deletion.
# The runtime returns a context-owned token,
# never a descriptor. Invocation completion closes remaining locks. The backing
# file remains present after release; do not unlink or replace it while used.
# Lock creation does not synchronize its parent; call sync_directory as needed.
# All writers must follow the same protocol. See durable-files.md for the exact
# Windows owner-ACL and ordinary DOS pathname profiles.
@intrinsic("file.acquire_file_lock")
pub fn acquire_file_lock(path: text, create: bool) -> Result<i64, text>

# Lock exactly the existing private 0600 file from a versioned rooted snapshot.
# The root and descendants must be same-user directories without group or
# other write access. This checks the opened inode and its anchored name after
# locking. The backing file is never created or changed. Advisory, nonblocking,
# and owned by the current execution context. Linux interpreter only.
@intrinsic("file.acquire_versioned_rooted_file_lock")
pub fn acquire_versioned_rooted_file_lock(root: text, root_identity: text, relative: text, expected_revision: text) -> Result<i64, text>

# Release only a live token owned by this execution context. Stale, foreign, and
# repeated-release tokens fail. Tokens are not reused during runtime lifetime.
@intrinsic("file.release_file_lock")
pub fn release_file_lock(token: i64) -> Result<bool, text>

# Ask whether this execution context still owns a live lock token. This does
# not release/reacquire the lock or inspect its pathname. Stale, foreign,
# unknown, zero and negative tokens return Ok(false) on POSIX and Windows.
# Invocation termination can retire a token while application objects remain.
@intrinsic("file.file_lock_is_held")
pub fn file_lock_is_held(token: i64) -> Result<bool, text>

# Create a new owner-only directory: POSIX mode 0700 or a protected Windows
# effective-user ACL, applied at creation without a permission-repair window.
# An existing entry is an error and is never adopted. Success means this call
# created an owned directory matching that platform's private profile.
# A POSIX umask that removes owner permissions causes an error and can leave
# the new directory in place;
# the runtime does not change the umask or repair permissions. Windows also
# leaves the new entry if its held-handle privacy verification fails.
# Parents are not created and are trusted; creation does not
# durably publish the new name, so call sync_directory when that is needed.
# Windows rejects ambiguous DOS names, UNC/device namespaces and ADS paths.
@intrinsic("file.create_private_directory")
pub fn create_private_directory(path: text) -> Result<bool, text>

# Is this entry a private regular file: regular, owned by the effective user,
# exactly one hard link, and POSIX mode 0600 or the Windows owner-only ACL
# profile? Windows requires the exact user SID and one full-access allow ACE,
# protected explicit or inherited; extra permissions and default owner groups
# do not match. A symlink/reparse is judged as itself and answers false.
#
# Error means the entry could not be inspected, which is distinct from an
# answer of false. Both are distinct from being safe to use: this inspects a
# path, so the entry can change before it is opened. Treat it as preflight and
# diagnosis, not as a guarantee; durable writes and lock acquisition perform
# their own checked no-follow opens.
@intrinsic("file.is_private_regular_file")
pub fn is_private_regular_file(path: text) -> Result<bool, text>

# Is this entry an effective-user-owned directory with POSIX mode 0700 or the
# Windows owner-only ACL profile (inheritable by files and directories)?
# The same inspection limits as is_private_regular_file apply. Trailing
# separators are rejected except for filesystem-root paths, preserving the
# final-component no-follow rule.
@intrinsic("file.is_private_directory")
pub fn is_private_directory(path: text) -> Result<bool, text>

# Append text to a file
@intrinsic("file.append_text")
pub fn append_text(path: text, content: text) -> Result<bool, text>

# Delete a file
@intrinsic("file.delete")
pub fn delete(path: text) -> Result<bool, text>

# Copy a file
@intrinsic("file.copy")
pub fn copy(source: text, dest: text) -> Result<bool, text>

# Move/rename a file
@intrinsic("file.move")
pub fn move(source: text, dest: text) -> Result<bool, text>

# Get file size in bytes
# When the file was last written, in milliseconds since the Unix epoch.
#
# Two ordinary jobs need this and neither can be done without it. A cache
# cannot tell whether what it holds is still current without re-reading the
# file, which defeats the cache. An HTTP server cannot send Last-Modified or
# answer If-Modified-Since, so every client re-fetches every unchanged file in
# full, forever.
#
# Milliseconds rather than the host's native resolution: a filesystem
# timestamp is not reliably finer than that across platforms, and a caller
# comparing two should not be comparing precision it does not have. The error
# carries neither the path nor the reason; ask `exists` to tell an absent file
# from an unreadable one.
# Shared interpreter/native implementation: floor the host timestamp to Unix
# milliseconds without sampling the current clock. Unchanged metadata is stable
# across repeated reads. Paths are UTF-8 and cannot contain NUL.
@intrinsic("file.modified_at")
pub fn modified_at(path: text) -> Result<i64, text>

@intrinsic("file.size")
pub fn size(path: text) -> Result<i64, text>

# =============================================================================
# Native Handle Intrinsics (Private)
# =============================================================================

@intrinsic("file.handle_open")
fn handle_open(path: text, mode: i32) -> i64
end fn

@intrinsic("file.handle_read")
fn handle_read(handle: i64, buf: ptr<u8>, len: i32) -> i32
end fn

@intrinsic("file.handle_write")
fn handle_write(handle: i64, buf: ptr<u8>, len: i32) -> i32
end fn

@intrinsic("file.handle_flush")
fn handle_flush(handle: i64) -> i32
end fn

@intrinsic("file.handle_close")
fn handle_close(handle: i64) -> i32
end fn

@intrinsic("file.handle_seek")
fn handle_seek(handle: i64, offset: i64, origin: i32) -> i64
end fn

# =============================================================================
# File Struct (for file handles)
# =============================================================================

pub struct File
    handle: i64  # Opaque runtime-owned handle token
    is_open: bool
    readable: bool
    writable: bool
end struct

pub fn open_file(path: text) -> Result<File, text>
    let handle = handle_open(path, 0)
    if handle < 0 then
        return Result.Error("File not found or access denied: " + path)
    end if
    return Result.Ok(File {
        handle: handle,
        is_open: true,
        readable: true,
        writable: false
    })
end fn

pub fn create_file(path: text) -> Result<File, text>
    let handle = handle_open(path, 1)
    if handle < 0 then
        return Result.Error("Failed to create file: " + path)
    end if
    return Result.Ok(File {
        handle: handle,
        is_open: true,
        readable: false,
        writable: true
    })
end fn

pub fn append_file(path: text) -> Result<File, text>
    let handle = handle_open(path, 2)
    if handle < 0 then
        return Result.Error("Failed to open file for append: " + path)
    end if
    return Result.Ok(File {
        handle: handle,
        is_open: true,
        readable: false,
        writable: true
    })
end fn

pub fn open_read_write_file(path: text) -> Result<File, text>
    let handle = handle_open(path, 3)
    if handle < 0 then
        return Result.Error("Failed to open file for reading and writing: " + path)
    end if
    return Result.Ok(File {
        handle: handle,
        is_open: true,
        readable: true,
        writable: true
    })
end fn

impl File
    pub fn open(path: text) -> Result<File, text>
        return open_file(path)
    end fn

    pub fn create(path: text) -> Result<File, text>
        return create_file(path)
    end fn

    pub fn append(path: text) -> Result<File, text>
        return append_file(path)
    end fn

    pub fn open_read_write(path: text) -> Result<File, text>
        return open_read_write_file(path)
    end fn

end impl

# =============================================================================
# Stream Trait Implementations
# =============================================================================

impl Read for File
    fn read(mut self, buffer: ptr<u8>, len: i32) -> Result<i32, text>
        if not self.is_open then return Result.Error("Read: File not open") end if
        if not self.readable then return Result.Error("Read: File not open for reading") end if
        let handle = self.handle
        let res = handle_read(handle, buffer, len)
        if res < 0 then return Result.Error("Read failed") end if
        return Result.Ok(res)
    end fn
end impl

impl Write for File
    fn write(mut self, buffer: ptr<u8>, len: i32) -> Result<i32, text>
        if not self.is_open then return Result.Error("Write: File not open") end if
        if not self.writable then return Result.Error("Write: File not open for writing") end if
        let handle = self.handle
        let res = handle_write(handle, buffer, len)
        if res < 0 then return Result.Error("Write failed") end if
        return Result.Ok(res)
    end fn

    fn flush(mut self) -> Result<bool, text>
        if not self.is_open then return Result.Error("Flush: File not open") end if
        if not self.writable then return Result.Error("Flush: File not open for writing") end if
        let res = handle_flush(self.handle)
        if res < 0 then return Result.Error("Flush failed") end if
        return Result.Ok(true)
    end fn
end impl

impl Seek for File
    fn seek(mut self, offset: i64, origin: i32) -> Result<i64, text>
        if not self.is_open then return Result.Error("Seek: File not open") end if
        let pos = handle_seek(self.handle, offset, origin)
        if pos < 0 then return Result.Error("Seek failed") end if
        return Result.Ok(pos)
    end fn
end impl

impl Close for File
    fn close(mut self) -> Result<bool, text>
        if self.is_open then
            let res = handle_close(self.handle)
            if res < 0 then return Result.Error("Close failed") end if
            self.is_open = false
        end if
        return Result.Ok(true)
    end fn
end impl
