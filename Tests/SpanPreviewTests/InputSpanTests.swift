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

  func test_prepend() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withLifetimeTracking { tracker in
          withInputSpan(
            capacity: capacity, count: count, tracker: tracker
          ) { span in
            var expected = Array(0 ..< count)
            for i in count ..< capacity {
              span.prepend(tracker.instance(for: i))
              expected.insert(i, at: 0)
              expectEqual(span.freeCapacity, capacity - expected.count)
              expectIterableContents(
                span.span, equivalentTo: expected, by: { $0.payload == $1 })
            }
            expectTrue(span.isFull)
            expectEqual(tracker.instances, capacity)
          }
        }
      }
    }
  }

  func test_prepend_repeating() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withEvery("n", in: 0 ... capacity - count) { n in
          withLifetimeTracking { tracker in
            withInputSpan(
              capacity: capacity, count: count, tracker: tracker
            ) { span in
              let value = tracker.instance(for: -1)
              span.prepend(repeating: value, count: n)
              expectEqual(span.count, count + n)
              for i in 0 ..< n {
                expectIdentical(span[i], value)
              }
              expectIterableContents(
                span.span,
                equivalentTo: Array(repeating: -1, count: n) + Array(0 ..< count),
                by: { $0.payload == $1 })
            }
          }
        }
      }
    }
  }

  func test_prepend_moving() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withEvery("c", in: 0 ... capacity - count) { c in
          withLifetimeTracking { tracker in
            withInputSpan(
              capacity: capacity, count: count, tracker: tracker
            ) { span in
              let source = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                .allocate(capacity: c)
              _ = unsafe source.initialize(
                fromContentsOf: tracker.instances(for: count ..< count + c))
              unsafe span.prepend(moving: source)
              unsafe source.deallocate()
              expectEqual(tracker.instances, count + c)
              expectIterableContents(
                span.span,
                equivalentTo: Array(count ..< count + c) + Array(0 ..< count),
                by: { $0.payload == $1 })
            }
          }
        }
      }
    }
  }

  enum CopySource: CaseIterable {
    case unsafeBufferPointer
    case span
  }

  func test_prepend_copying() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withEvery("c", in: 0 ... capacity - count) { c in
          withEvery("source", in: CopySource.allCases) { source in
            withLifetimeTracking { tracker in
              withInputSpan(
                capacity: capacity, count: count, tracker: tracker
              ) { span in
                let extras = tracker.instances(for: count ..< count + c)
                let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                  .allocate(capacity: c)
                _ = unsafe buffer.initialize(fromContentsOf: extras)
                switch source {
                case .unsafeBufferPointer:
                  unsafe span.prepend(copying: UnsafeBufferPointer(buffer))
                case .span:
                  let items = unsafe Span(
                    _unsafeElements: UnsafeBufferPointer(buffer))
                  span.prepend(copying: items)
                }
                unsafe buffer.deinitialize()
                unsafe buffer.deallocate()
                for i in 0 ..< c {
                  expectIdentical(span[i], extras[i])
                }
                expectIterableContents(
                  span.span,
                  equivalentTo: Array(count ..< count + c) + Array(0 ..< count),
                  by: { $0.payload == $1 })
              }
            }
          }
        }
      }
    }
  }

  func test_removeFirst_k() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withEvery("k", in: 0 ... count) { k in
          withLifetimeTracking { tracker in
            withInputSpan(
              capacity: capacity, count: count, tracker: tracker
            ) { span in
              span.removeFirst(k)
              expectEqual(tracker.instances, count - k)
              expectEqual(span.count, count - k)
              expectEqual(span.freeCapacity, capacity - count + k)
              expectIterableContents(
                span.span, equivalentTo: k ..< count, by: { $0.payload == $1 })
              for i in (0 ..< k).reversed() {
                span.prepend(tracker.instance(for: i))
              }
              expectIterableContents(
                span.span, equivalentTo: 0 ..< count, by: { $0.payload == $1 })
            }
          }
        }
      }
    }
  }

  func test_consumePrefix() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withEvery("n", in: 0 ... count + 2) { n in
          withLifetimeTracking { tracker in
            withInputSpan(
              capacity: capacity, count: count, tracker: tracker
            ) { span in
              let c = Swift.min(n, count)
              var prefix = span.consumePrefix(upTo: n)
              expectEqual(prefix.count, c)
              expectEqual(prefix.capacity, c)
              expectTrue(prefix.isFull)
              expectIterableContents(
                prefix.span, equivalentTo: 0 ..< c, by: { $0.payload == $1 })
              if let first = prefix.popFirst() {
                expectEqual(first.payload, 0)
              }
              expectIterableContents(
                prefix.span, equivalentTo: Swift.min(1, c) ..< c,
                by: { $0.payload == $1 })
              _ = consume prefix
              expectEqual(tracker.instances, count - c)
              expectEqual(span.count, count - c)
              expectEqual(span.freeCapacity, capacity - count + c)
              expectIterableContents(
                span.span, equivalentTo: c ..< count, by: { $0.payload == $1 })
            }
          }
        }
      }
    }
  }

  func test_finalize() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withEvery("k", in: 0 ... count) { k in
          withEvery("isSlice", in: [false, true]) { isSlice in
            withLifetimeTracking { tracker in
              let whole = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                .allocate(capacity: capacity + 2)
              let start = isSlice ? 1 : 0
              let buffer = unsafe UnsafeMutableBufferPointer(
                rebasing: whole[start ..< start + capacity])
              for i in 0 ..< count {
                unsafe buffer.initializeElement(
                  at: capacity - count + i, to: tracker.instance(for: i))
              }
              let remaining: Int
              if isSlice {
                var span = unsafe InputSpan(
                  buffer: whole[start ..< start + capacity],
                  initializedCount: count)
                expectEqual(span.capacity, capacity)
                for _ in 0 ..< k { _ = span.popFirst() }
                remaining = unsafe span.finalize(
                  for: whole[start ..< start + capacity])
              } else {
                var span = unsafe InputSpan(
                  buffer: buffer, initializedCount: count)
                for _ in 0 ..< k { _ = span.popFirst() }
                remaining = unsafe span.finalize(for: buffer)
              }
              expectEqual(remaining, count - k)
              expectEqual(tracker.instances, count - k)
              for i in 0 ..< remaining {
                expectEqual(unsafe buffer[capacity - remaining + i].payload, k + i)
              }
              unsafe buffer.extracting((capacity - remaining)...).deinitialize()
              unsafe whole.deallocate()
            }
          }
        }
      }
    }
  }

  enum ConsumerPolicy: CaseIterable {
    case takeAll
    case takeNone
    case takeOne
  }

  func test_consumeAll() {
    withEvery("capacity", in: [0, 1, 2, 5, 10]) { capacity in
      withEvery("count", in: 0 ... capacity) { count in
        withEvery("policy", in: ConsumerPolicy.allCases) { policy in
          withLifetimeTracking { tracker in
            withInputSpan(
              capacity: capacity, count: count, tracker: tracker
            ) { span in
              var consumed: [Int] = []
              span._consumeAll { items in
                expectEqual(items.count, count)
                switch policy {
                case .takeAll:
                  while let item = items.popFirst() {
                    consumed.append(item.payload)
                  }
                case .takeNone:
                  break
                case .takeOne:
                  if let item = items.popFirst() {
                    consumed.append(item.payload)
                  }
                }
              }
              expectTrue(span.isEmpty)
              expectEqual(span.freeCapacity, capacity)
              expectEqual(tracker.instances, 0)
              switch policy {
              case .takeAll:
                expectEqual(consumed, Array(0 ..< count))
              case .takeNone:
                expectEqual(consumed, [])
              case .takeOne:
                expectEqual(consumed, Array(0 ..< Swift.min(1, count)))
              }
            }
          }
        }
      }
    }
  }

  func test_nilBuffer() {
    let buffer = unsafe UnsafeMutableBufferPointer<Int>(start: nil, count: 0)
    withEvery("isDefault", in: [false, true]) { isDefault in
      var span = isDefault
        ? InputSpan<Int>()
        : unsafe InputSpan(buffer: buffer, initializedCount: 0)
      expectEqual(span.capacity, 0)
      expectEqual(span.freeCapacity, 0)
      expectTrue(span.isEmpty)
      expectTrue(span.isFull)
      unsafe span.prepend(moving: buffer)
      unsafe span.prepend(copying: UnsafeBufferPointer(buffer))
      span.prepend(repeating: 42, count: 0)
      span.removeFirst(0)
      expectEqual(span.mutableSpan.count, 0)
      let prefix = span.consumePrefix(upTo: 3)
      expectEqual(prefix.capacity, 0)
      expectTrue(prefix.isEmpty)
      _ = consume prefix
      span._consumeAll { expectTrue($0.isEmpty) }
      expectTrue(span.isEmpty)
      expectEqual(unsafe span.finalize(for: buffer), 0)
    }
  }
}
#endif
