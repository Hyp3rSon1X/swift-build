//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See http://swift.org/LICENSE.txt for license information
// See http://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

import SWBLibc

/// Returns freed memory to the system from time to time, from its creation until `stop()`.
///
/// glibc keeps nearly all memory that a build frees (planned Swift driver jobs, messages, command output) for later allocations, because blocks which
/// are still in use lie between the free ones. Late in a large build, most of the process's memory can be free but still count against the system or a
/// container's limit, while compilers and linkers need it. Other allocators return freed memory on their own, so there this does nothing.
public struct MemoryTrimming: Sendable {
    #if os(Linux) && canImport(Glibc)
    private let task: _Concurrency.Task<Void, Never>
    #endif

    public init() {
        #if os(Linux) && canImport(Glibc)
        task = _Concurrency.Task {
            let shortestPause = Duration.seconds(5)
            var pause = shortestPause
            while (try? await _Concurrency.Task.sleep(for: pause)) != nil {
                let cost = ContinuousClock().measure { _ = malloc_trim(0) }
                // Trimming takes a few ms per GiB. Never spend more than about 2% of the time on it.
                pause = max(shortestPause, cost * 50)
            }
        }
        #endif
    }

    /// Stops the periodic trimming and returns the memory that is free now.
    public func stop() {
        #if os(Linux) && canImport(Glibc)
        task.cancel()
        _ = malloc_trim(0)
        #endif
    }
}
