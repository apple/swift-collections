//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2024 - 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

#if COLLECTIONS_SINGLE_MODULE
import Collections
#else
import _CollectionsTestSupport
import SpanPreview
#endif

#if UnstableContainersPreview
final class InputSpanTests: CollectionTestCase {
  // FIXME
  func test_dummy() {

  }

  func withInputSpan(
    capacity: Int,
    count: Int,
    tracker: LifetimeTracker,
    _ body: (inout InputSpan<LifetimeTracked<Int>>) -> Void
  ) {
    let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
      .allocate(capacity: capacity)
    for i in 0 ..< count {
      unsafe buffer.initializeElement(
        at: capacity - count + i, to: tracker.instance(for: i))
    }
    var span = unsafe InputSpan(buffer: buffer, initializedCount: count)
    body(&span)
    _ = consume span
    unsafe buffer.deallocate()
  }

  func test_removeAll() {
    for capacity in [0, 1, 5, 10] {
      for count in 0 ... capacity {
        withLifetimeTracking { tracker in
          withInputSpan(
            capacity: capacity, count: count, tracker: tracker
          ) { span in
            span.removeAll()
            expectTrue(span.isEmpty)
            expectEqual(tracker.instances, 0)
          }
        }
      }
    }
  }

  func test_freeCapacity_isFull() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withLifetimeTracking { tracker in
          withInputSpan(
            capacity: capacity, count: count, tracker: tracker
          ) { span in
            expectEqual(span.capacity, capacity)
            expectEqual(span.count, count)
            expectEqual(span.freeCapacity, capacity - count)
            expectEqual(span.isEmpty, count == 0)
            expectEqual(span.isFull, count == capacity)
          }
        }
      }
    }
  }

  func test_subscript() {
    func modify(_ item: inout LifetimeTracked<Int>, to value: Int) {
      item = LifetimeTracked(value, for: item.tracker)
    }

    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withLifetimeTracking { tracker in
          withInputSpan(
            capacity: capacity, count: count, tracker: tracker
          ) { span in
            for i in 0 ..< count {
              expectEqual(span[i].payload, i)
            }
            for i in 0 ..< count {
              span[i] = tracker.instance(for: 100 + i)
              expectEqual(tracker.instances, count)
            }
            expectIterableContents(
              span.span, equivalentTo: 100 ..< 100 + count,
              by: { $0.payload == $1 })
            for i in 0 ..< count {
              modify(&span[i], to: 200 + i)
              expectEqual(tracker.instances, count)
            }
            expectIterableContents(
              span.span, equivalentTo: 200 ..< 200 + count,
              by: { $0.payload == $1 })
          }
        }
      }
    }
  }

  func test_mutableSpan() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withLifetimeTracking { tracker in
          withInputSpan(
            capacity: capacity, count: count, tracker: tracker
          ) { span in
            do {
              var mutable = span.mutableSpan
              expectEqual(mutable.count, count)
              for i in 0 ..< count {
                expectEqual(mutable[i].payload, i)
                mutable[i] = tracker.instance(for: 100 + i)
              }
            }
            expectEqual(tracker.instances, count)
            expectEqual(span.count, count)
            expectIterableContents(
              span.span, equivalentTo: 100 ..< 100 + count,
              by: { $0.payload == $1 })
          }
        }
      }
    }
  }
}
#endif
