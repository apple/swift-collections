//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

import CollectionsBenchmark
import BasicContainers

/// The minimum duration of a measured batch of runs. Batching keeps the
/// clock's resolution and overhead from distorting results for small inputs.
fileprivate let _minimumBatchDuration = Time.microsecond.duration * 20

/// The maximum number of runs in a measured batch.
fileprivate let _maximumBatchSize = 1 << 16

extension Benchmark {
  /// Like `addSimple`, but the value returned by `body` is destroyed outside
  /// the measured section, so that benchmarks of operations that construct a
  /// container do not also measure the cost of destroying it.
  ///
  /// To get accurate results for small inputs, `body` is run in batches,
  /// keeping all results alive until the batch is measured.
  public mutating func addSimpleExcludingDestruction<Input, Result: ~Copyable>(
    title: String,
    input: Input.Type,
    body: @escaping (Input) -> Result
  ) {
    self.addExcludingDestruction(title: title, input: input) { input in
      return { body(input) }
    }
  }

  /// Like `add`, but the task returns a value that is destroyed outside the
  /// measured section, so that benchmarks of operations that construct a
  /// container do not also measure the cost of destroying it.
  ///
  /// `body` is called once per input to perform any (unmeasured) setup; it
  /// returns the closure to measure, or nil to skip the input.
  /// To get accurate results for small inputs, the returned closure is run in
  /// batches, keeping all results alive until the batch is measured.
  public mutating func addExcludingDestruction<Input, Result: ~Copyable>(
    title: String,
    input: Input.Type,
    body: @escaping (Input) -> (() -> Result)?
  ) {
    self.add(title: title, input: input) { input in
      guard let task = body(input) else { return nil }
      return { timer in
        var batchSize = 1
        while true {
          var results = UniqueArray<Result>(minimumCapacity: batchSize)
          let start = Tick.now
          for _ in 0 ..< batchSize {
            results.append(task())
          }
          let elapsed = Time.since(start)
          if elapsed.duration >= _minimumBatchDuration
              || batchSize >= _maximumBatchSize {
            timer.elapsedTime = Time(elapsed.duration / batchSize)
            return // `results` gets destroyed after the measurement.
          }
          batchSize &*= 2
        }
      }
    }
  }

  /// Add a benchmark that measures the time needed to destroy the value
  /// returned by `build`. (The time spent in `build` is not measured.)
  ///
  /// To get accurate results for small inputs, values are built and
  /// destroyed in batches.
  public mutating func addDestruction<Input, Result: ~Copyable>(
    title: String,
    input: Input.Type,
    build: @escaping (Input) -> Result
  ) {
    self.add(title: title, input: input) { input in
      return { timer in
        var batchSize = 1
        while true {
          var results = UniqueArray<Result>(minimumCapacity: batchSize)
          for _ in 0 ..< batchSize {
            results.append(build(input))
          }
          let start = Tick.now
          _ = consume results
          let elapsed = Time.since(start)
          if elapsed.duration >= _minimumBatchDuration
              || batchSize >= _maximumBatchSize {
            timer.elapsedTime = Time(elapsed.duration / batchSize)
            return
          }
          batchSize &*= 2
        }
      }
    }
  }
}
