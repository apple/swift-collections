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

import XCTest
#if COLLECTIONS_SINGLE_MODULE
import Collections
#else
import _CollectionsTestSupport
import InternalCollectionsUtilities
import BasicContainers
#endif
import ContainersPreview

#if compiler(>=6.4) && UnstableHashedContainers

fileprivate struct Pair: Hashable {
  var first: Int
  var second: Int

  init(_ first: Int, _ second: Int) {
    self.first = first
    self.second = second
  }

  static func ==(left: Self, right: Self) -> Bool {
    left.first == right.first && left.second == right.second
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(first)
    hasher.combine(second)
  }
}

fileprivate struct Employee: ~Copyable {
  let id: Int
  var name: String?
  var age: Int?
}

extension Employee: Equatable {
  fileprivate static func ==(lhs: borrowing Self, rhs: borrowing Self) -> Bool {
    lhs.id == rhs.id
  }
}
extension Employee: Hashable {
  fileprivate func hash(into hasher: inout Hasher) {
    hasher.combine(id)
  }
}

func expectConsistentSet<Element: ~Copyable>(
  _ set: borrowing RigidSet<Element>,
  file: StaticString = #filePath,
  line: UInt = #line
) {
  var failed = false
  set._checkInvariants { message in
    if !failed {
      set._dump(bitmap: true, buckets: true)
      failed = true
    }
    expectFailure(message, file: file, line: line)
  }
}

class RigidSetTests: CollectionTestCase {
  func test_memory_layout() {
    let word = MemoryLayout<Int>.size
    expectEqual(MemoryLayout<RigidSet<Int>>.stride, 6 * word)
    expectEqual(MemoryLayout<RigidSet<Int>?>.stride, 6 * word)
  }

  func test_sendable_conformance_static() {
    // Compile-time assertion: RigidSet conforms to Sendable when its contents do.
    func requireSendable<T: Sendable & ~Copyable>(_ type: T.Type) {}
    requireSendable(RigidSet<Int>.self)
    requireSendable(RigidSet<String>.self)
  }

  func test_empty() {
    let s = RigidSet<Int>()
    expectEqual(s.count, 0)
    expectTrue(s.isEmpty)
    expectTrue(s.isFull)
    expectEqual(s.capacity, 0)
    expectEqual(s.freeCapacity, 0)
    expectConsistentSet(s)
  }

  func test_init_capacity() {
    withSome("capacity", in: 0 ..< 1000) { capacity in
      let s = RigidSet<Int>(capacity: capacity)
      expectEqual(s.count, 0)
      expectTrue(s.isEmpty)
      expectEqual(s.isFull, capacity == 0)
      expectEqual(s.capacity, capacity)
      expectEqual(s.freeCapacity, capacity)
      expectConsistentSet(s)
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_get() {
    withLifetimeTracking { tracker in
      var s = RigidSet<LifetimeTracked<Employee>>(capacity: 5)
      let alex = Employee(id: 0, name: "Alex", age: 25)
      let first = tracker.instance(for: alex)
      expectNil(s.insert(first))
      
      let employeeZero = Employee(id: 0)
      let second = tracker.instance(for: employeeZero)
      let maybeEmployeeZeroRef = s.get(second)
      expectNotNil(maybeEmployeeZeroRef) { employeeZeroRef in
        expectEqual(employeeZeroRef.value.payload.id, 0)
        expectEqual(employeeZeroRef.value.payload.name, "Alex")
        expectEqual(employeeZeroRef.value.payload.age, 25)
      }
      
      let employeeOne = Employee(id: 1)
      let third = tracker.instance(for: employeeOne)
      let maybeEmployeeOneRef = s.get(third)
      expectNil(maybeEmployeeOneRef)
    }
  }
  
  func test_insert_one_small() {
    withLifetimeTracking { tracker in
      var s = RigidSet<LifetimeTracked<Int>>(capacity: 5)
      let first = tracker.instance(for: 42)
      expectNil(s.insert(first))
      let second = tracker.instance(for: 42)
      expectIdentical(s.insert(second), second)

      expectTrue(s.contains(first))
      expectTrue(s.contains(second))
      _ = consume first
      expectTrue(s.contains(second))

      expectEqual(s.count, 1)
      expectFalse(s.isEmpty)
      expectFalse(s.isFull)
      expectEqual(s.capacity, 5)
      expectEqual(s.freeCapacity, 4)

      expectConsistentSet(s)
    }
  }

  func test_init_capacity_initializingWith() {
    // Regression test for https://github.com/apple/swift-collections/issues/774:
    // without the `UnstableContainersPreview` trait, `insert(addingCount:initializingWith:)`
    // never terminated because the batch loop didn't update its `remainder` bookkeeping.
    var calls = 0
    let fillTwo: (inout OutputSpan<Int>) -> Void = { span in
      calls += 1
      span.append(1)
      span.append(2)
    }

    // Exact fill: the batch fills its whole span.
    let a = RigidSet<Int>(capacity: 2, initializingWith: fillTwo)
    expectEqual(a.count, 2)
    expectEqual(calls, 1)
    expectTrue(a.contains(1))
    expectTrue(a.contains(2))
    expectConsistentSet(a)

    // Short fill: the initializer stops before the span is full.
    calls = 0
    let b = RigidSet<Int>(capacity: 4, initializingWith: fillTwo)
    expectEqual(b.count, 2)
    expectEqual(calls, 1)
    expectConsistentSet(b)

    calls = 0
    var c = RigidSet<Int>(capacity: 8)
    c.insert(addingCount: 5, initializingWith: fillTwo)
    expectEqual(c.count, 2)
    expectEqual(calls, 1)
    expectConsistentSet(c)

    calls = 0
    let d = UniqueSet<Int>(minimumCapacity: 4, initializingWith: fillTwo)
    expectEqual(d.count, 2)
    expectEqual(calls, 1)
  }

  func test_insert_one_large() {
    withLifetimeTracking { tracker in
      var s = RigidSet<LifetimeTracked<Int>>(capacity: 20)
      let first = tracker.instance(for: 42)
      expectNil(s.insert(first))
      let second = tracker.instance(for: 42)
      expectIdentical(s.insert(second), second)

      expectTrue(s.contains(first))
      expectTrue(s.contains(second))
      _ = consume first
      expectTrue(s.contains(second))

      expectEqual(s.count, 1)
      expectFalse(s.isEmpty)
      expectFalse(s.isFull)
      expectEqual(s.capacity, 20)
      expectEqual(s.freeCapacity, 19)

      expectConsistentSet(s)
    }
  }

  func test_update_one_small() {
    withLifetimeTracking { tracker in
      var s = RigidSet<LifetimeTracked<Int>>(capacity: 5)
      let first = tracker.instance(for: 42)
      expectNil(s.update(with: first))
      let second = tracker.instance(for: 42)
      expectIdentical(s.update(with: second), first)

      expectTrue(s.contains(first))
      expectTrue(s.contains(second))
      _ = consume second
      expectTrue(s.contains(first))

      expectEqual(s.count, 1)
      expectFalse(s.isEmpty)
      expectFalse(s.isFull)
      expectEqual(s.capacity, 5)
      expectEqual(s.freeCapacity, 4)

      expectConsistentSet(s)
    }
  }

  func test_update_one_large() {
    withLifetimeTracking { tracker in
      var s = RigidSet<LifetimeTracked<Int>>(capacity: 20)
      let first = tracker.instance(for: 42)
      expectNil(s.update(with: first))
      let second = tracker.instance(for: 42)
      expectIdentical(s.update(with: second), first)

      expectTrue(s.contains(first))
      expectTrue(s.contains(second))
      _ = consume second
      expectTrue(s.contains(first))

      expectEqual(s.count, 1)
      expectFalse(s.isEmpty)
      expectFalse(s.isFull)
      expectEqual(s.capacity, 20)
      expectEqual(s.freeCapacity, 19)

      expectConsistentSet(s)
    }
  }

  func test_insert_full() {
    withEvery("capacity", in: [0, 1, 2, 10, 100, 1000]) { capacity in
      withLifetimeTracking { tracker in
        var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)
        for i in 0 ..< capacity {
          let new = tracker.instance(for: i)
          let remnant = s.insert(new)
          expectNil(remnant)
          expectConsistentSet(s)
        }
        expectEqual(s.count, capacity)
        expectEqual(s.isEmpty, capacity == 0)
        expectTrue(s.isFull)
        expectEqual(s.capacity, capacity)
        expectEqual(s.freeCapacity, 0)

        for i in 0 ..< capacity {
          let dupe = tracker.instance(for: i)
          if s.contains(dupe) {
            expectIdentical(s.insert(dupe), dupe)
          } else {
            expectFailure("\(dupe.payload) not found")
          }
        }

        expectConsistentSet(s)
      }
    }
  }

  func test_update_full() {
    withEvery("capacity", in: [0, 1, 2, 10, 100, 200, 1000]) { capacity in
      withLifetimeTracking { tracker in
        var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)
        for i in 0 ..< capacity {
          let new = tracker.instance(for: i)
          let old = s.update(with: new)
          expectNil(old)
          expectConsistentSet(s)
        }
        expectEqual(s.count, capacity)
        expectEqual(s.isEmpty, capacity == 0)
        expectTrue(s.isFull)
        expectEqual(s.capacity, capacity)
        expectEqual(s.freeCapacity, 0)

        for i in 0 ..< capacity {
          let new = tracker.instance(for: i)
          let old = s.update(with: new)
          expectNotNil(old) { old in
            expectNotIdentical(old, new)
          }
        }
        expectEqual(s.count, capacity)
        expectEqual(s.isEmpty, capacity == 0)
        expectTrue(s.isFull)
        expectEqual(s.capacity, capacity)
        expectEqual(s.freeCapacity, 0)

        for i in 0 ..< capacity {
          let dupe = tracker.instance(for: i)
          expectTrue(s.contains(dupe), "\(dupe) not found")
        }

        expectConsistentSet(s)
      }
    }
  }

  func test_bucketIterator_consistency() {
    withEvery("capacity", in: [0, 1, 2, 3, 4, 10, 100, 200]) { capacity in
      withEvery("maxCount", in: [1, 2, 3, Int.max]) { maxCount in
        withLifetimeTracking { tracker in
          var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)
          withEvery("i", in: 0 ..< capacity) { i in
            s.insert(tracker.instance(for: i))

            var it = unsafe s._table.makeBucketIterator()
            var j = unsafe s._table.startBucket
            while let next = it.nextOccupiedRegion(maxCount: maxCount) {
              expectFalse(next.isEmpty, "Empty chunk; j: \(j), next: \(next)")
              expectLessThanOrEqual(
                next.upperBound.offset - next.lowerBound.offset,
                maxCount,
                "Overlong chunk")
              if maxCount == Int.max, unsafe j > s._table.startBucket {
                expectGreaterThan(
                  next.lowerBound, j,
                  "Unnecessarily split run of occupied buckets")
              }
              while j < next.lowerBound {
                context.withTrace("j: \(j)") {
                  expectFalse(unsafe s._table.bitmap.isOccupied(j))
                }
                unsafe s._table.formBucket(after: &j)
              }
              while j < next.upperBound {
                context.withTrace("j: \(j)") {
                  expectTrue(unsafe s._table.isOccupied(j))
                }
                unsafe s._table.formBucket(after: &j)
              }
            }
          }
        }
      }
    }
  }

  func test_bucketIterator_regions() {
    // Greedily split runs of buckets matching `value` into chunks.
    func chunks(
      of value: Bool, in flags: [Bool], from start: Int, maxCount: Int
    ) -> [Range<Int>] {
      var result: [Range<Int>] = []
      var i = start
      while i < flags.count {
        guard flags[i] == value else { i += 1; continue }
        var j = i
        while j < flags.count, flags[j] == value, j - i < maxCount { j += 1 }
        result.append(i ..< j)
        i = j
      }
      return result
    }

    withEvery("scale", in: 4 ... 8 as ClosedRange<UInt8>) { scale in
      let capacity = _HTable.maximumCapacity(forScale: scale)
      withEvery("count", in: [capacity / 2, capacity]) { count in
        var s = RigidSet<Int>(capacity: capacity)
        for i in 0 ..< count {
          s.insert(i)
        }
        let bucketCount = unsafe Int(s._table.bucketCount)
        let occupied = (0 ..< bucketCount).map {
          unsafe s._table.bitmap.isOccupied(_HTable.Bucket(offset: $0))
        }
        withEvery("start", in: 0 ... bucketCount) { start in
          // Sample end buckets, including some around word boundaries.
          let wordStart = start & ~63
          let ends = Set(
            [start, start + 1, start + 5, bucketCount]
            + [63, 64, 65, 127, 128, 129].map { wordStart + $0 }
          ).filter { $0 >= start && $0 <= bucketCount }.sorted()
          withEvery("end", in: ends) { end in
            let startBucket = _HTable.Bucket(offset: start)
            let endBucket = _HTable.Bucket(offset: end)
            let expected = Array(occupied[..<end])
            var it = unsafe s._table.makeBucketIterator(
              from: startBucket, to: endBucket)
            var flags: [Bool] = []
            while !it.isAtEnd {
              flags.append(it.isOccupied)
              it.advanceToNextBit()
            }
            expectEqualElements(flags, expected[start...])

            withEvery("maxCount", in: [1, 3, 64, Int.max]) { maxCount in
              withEvery("value", in: [true, false]) { value in
                var it = unsafe s._table.makeBucketIterator(
                  from: startBucket, to: endBucket)
                var actual: [Range<Int>] = []
                while true {
                  let next = value
                    ? it.nextOccupiedRegion(maxCount: maxCount)
                    : it.nextUnoccupiedRegion(maxCount: maxCount)
                  guard let next else { break }
                  actual.append(
                    next.lowerBound.offset ..< next.upperBound.offset)
                }
                expectEqualElements(
                  actual,
                  chunks(
                    of: value, in: expected, from: start, maxCount: maxCount))
              }
            }
          }
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_validate_Container() {
    withEvery("count", in: [0, 10, 100, 1000]) { count in
      withLifetimeTracking { tracker in
        var items: RigidSet<LifetimeTrackedStruct<Int>> = .init(capacity: count)
        for i in 0 ..< count {
          guard items.insert(tracker.structInstance(for: i)) == nil else {
            expectFailure("Duplicate item \(i)")
            return
          }
        }

        // Get expected contents by iterating once.
        var expected: [Int] = []
        for v in items {
          expected.append(v.payload)
        }

        //items._dump(bitmap: true)
        checkContainer(
          items,
          expectedContents: expected,
          by: { $0.payload == $1 })
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_borrowing_iterator_subranges() {
    // Include full tables, which have long runs of occupied buckets that
    // cross word boundaries.
    let counts = [0, 3, _HTable.maximumUnhashedCount]
      + (4 ... 9).map { _HTable.maximumCapacity(forScale: $0) }
    withEvery("count", in: counts) { count in
      var s = RigidSet<Int>(capacity: count)
      for i in 0 ..< count {
        s.insert(i)
      }
      var indices: [RigidSet<Int>.Index] = []
      var i = s.startIndex
      while i != s.endIndex {
        indices.append(i)
        i = s.index(after: i)
      }
      indices.append(s.endIndex)
      let step = Swift.max(1, indices.count / 16)
      let offsets = Array(stride(from: 0, to: indices.count - 1, by: step))
        + [indices.count - 1]
      withEvery("a", in: offsets) { a in
        withEvery("b", in: offsets.filter { $0 >= a }) { b in
          withEvery("maxCount", in: [1, 3, 64, Int.max]) { maxCount in
            var it = s.makeBorrowingIterator(from: indices[a], to: indices[b])
            var pos = a
            while true {
              expectEqual(s.currentIndex(of: &it), indices[pos])
              let span = it.nextSpan(maxCount: maxCount)
              if span.isEmpty { break }
              expectLessThanOrEqual(span.count, maxCount)
              for k in span.indices {
                guard pos < b else {
                  expectFailure("Iterator went past its end")
                  return
                }
                expectEqual(span[k], s[indices[pos]])
                pos += 1
              }
              if maxCount == .max, pos < b {
                // Spans must cover entire runs of occupied buckets.
                expectNotEqual(
                  indices[pos]._offset, indices[pos - 1]._offset + 1,
                  "Span ended early")
              }
            }
            expectEqual(pos, b)
          }
        }
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_borrowing_iterator_from_endIndex() {
    withEvery("capacity", in: [0, 1, 10, 28, 29, 100, 1000]) { capacity in
      var s = RigidSet<Int>(capacity: capacity)
      for i in 0 ..< capacity {
        s.insert(i)
      }
      var it = s.makeBorrowingIterator(from: s.endIndex, to: s.endIndex)
      expectTrue(it.nextSpan().isEmpty)
    }
  }
#endif

  func test_probeLengths() {
    let c1 = 500
    let scale = _HTable.minimumScale(forCapacity: c1)
    let c2 = _HTable.maximumCapacity(forScale: scale)
    var set = RigidSet<Int>(capacity: c2)
    for i in 0 ..< c2 {
      set.insert(i)
    }
    expectConsistentSet(set)
  }

#if UnstableContainersPreview
  func test_borrowing_iterator() {
    withEvery("capacity", in: [0, 1, 2, 3, 4, 10, 100, 1000]) { capacity in
      withEvery("maxCount", in: [1, 2, 3, Int.max]) { maxCount in
        withLifetimeTracking { tracker in
          var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)
          withEvery("i", in: 0 ..< capacity) { i in
            s.insert(tracker.instance(for: i))

            var expected = Set(0 ... i)
            var it = s.makeBorrowingIterator()
            while true {
              let next = it.nextSpan(maxCount: maxCount)
              guard !next.isEmpty else { break }
              expectLessThanOrEqual(next.count, maxCount)
              for j in next.indices {
                let v = next[j].payload
                expectEqual(expected.remove(v), v, "Unexpected item \(v)")
              }
            }
            expectEqual(expected.count, 0, "Iterator skipped items \(expected)")
          }
        }
      }
    }
  }
#endif

  func test_iteration_order_for_small_sets() {
    let c = _HTable.maximumUnhashedCount
    var set = RigidSet<Int>(capacity: c)
    for i in 0 ..< c {
      set.insert(i)
    }
    var items: [Int] = []
    var i = set.startIndex
    while i != set.endIndex {
      items.append(set[i])
      i = set.index(after: i)
    }
    // The order of items is deterministic, but it should appear somewhat random
    expectEqualElements(items, [1, 3, 5, 6, 0, 4, 2])
  }

  func test_iteration_indexAfter() {
    withEvery("capacity", in: [0, 1, 2, 10, 100, 200]) { capacity in
      withLifetimeTracking { tracker in
        var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)
        withEvery("payload", in: 0 ..< capacity) { payload in
          let item = tracker.instance(for: payload)
          s.insert(item)

          var seen: Set<Int> = []
          var i = s.startIndex
          while i != s.endIndex {
            let payload = s[i].payload
            expectTrue(seen.insert(payload).inserted, "Duplicate item \(payload)")
            i = s.index(after: i)
          }
          expectEqual(seen.count, payload + 1)
        }
      }
    }
  }

#if UnstableContainersPreview
  func test_insert_producer() {
    withEvery("capacity", in: [0, 1, 2, 4, 10, 100, 200]) { capacity in
      withEvery("count", in: 0 ..< capacity) { count in
        withLifetimeTracking { tracker in
          var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)

          var p = CustomProducer<LifetimeTracked<Int>, Never>(
            underestimatedCount: 0
          ) { offset in
            guard offset < count else { return nil }
            return tracker.instance(for: offset)
          }
          s.insert(from: &p)
          expectConsistentSet(s)

          expectEqual(s.capacity, capacity)
          expectEqual(s.count, count)

          var seen: Set<Int> = []
          var index = s.startIndex
          while index != s.endIndex {
            let payload = s[index].payload
            expectTrue(seen.insert(payload).inserted, "Duplicate item \(payload)")
            index = s.index(after: index)
          }
        }
      }
    }
  }
#endif

#if UnstableContainersPreview
  func test_insert_drain() {
    withEvery("capacity", in: [0, 1, 2, 4, 10, 100, 200]) { capacity in
      withEvery("count", in: 0 ..< capacity) { count in
        withEvery("chunkSize", in: [1, 2, 10, 100, 1000]) { chunkSize in
          withLifetimeTracking { tracker in
            var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)

            var drain = CustomDrain<LifetimeTracked<Int>>(
              count: count,
              chunkSize: chunkSize
            ) { i in
              tracker.instance(for: i)
            }
            s.insert(from: &drain)
            expectConsistentSet(s)

            expectEqual(s.capacity, capacity)
            expectEqual(s.count, count)

            var seen: Set<Int> = []
            var index = s.startIndex
            while index != s.endIndex {
              let payload = s[index].payload
              expectTrue(seen.insert(payload).inserted, "Duplicate item \(payload)")
              index = s.index(after: index)
            }
          }
        }
      }
    }
  }

  func test_insert_drain_maxCount() {
    withEvery("capacity", in: [5, 10, 100]) { capacity in
      withEvery("drainLength", in: [0, 1, 2, 4, 10, capacity]) { drainLength in
        withEvery("maxCount", in: [0, 1, 2, 3, 5]) { maxCount in
          withEvery("chunkSize", in: [1, 2, 3, 10]) { chunkSize in
            withLifetimeTracking { tracker in
              var s = RigidSet<LifetimeTracked<Int>>(capacity: capacity)

              var drain = CustomDrain<LifetimeTracked<Int>>(
                count: drainLength,
                chunkSize: chunkSize
              ) { i in
                tracker.instance(for: i)
              }
              s.insert(addingCount: maxCount, from: &drain)
              expectConsistentSet(s)

              let expectedCount = Swift.min(maxCount, drainLength)
              expectEqual(s.count, expectedCount)
            }
          }
        }
      }
    }
  }
#endif

  func test_remove_one() {
    withEvery("count", in: [0, 1, 2, 4, 10, 100, 500]) { count in
      withEvery("item", in: 0 ..< count) { item in
        withLifetimeTracking { tracker in
          var set = RigidSet<LifetimeTracked<Int>>(capacity: count)
          for i in 0 ..< count {
            let instance = tracker.instance(for: i)
            set.insert(instance)
          }
          expectEqual(set.count, count)

          let dupe = tracker.instance(for: item)
          let removed = set.remove(dupe)
          expectNotNil(removed) {
            expectNotIdentical($0, dupe)
            expectEqual($0.payload, item)
          }
          expectConsistentSet(set)

          expectEqual(set.count, count - 1)

          withEvery("j", in: 0 ..< count) { j in
            let found = set.contains(tracker.instance(for: j))
            expectEqual(found, j != item)
          }
        }
      }
    }
  }

  func test_remove_all() {
    withEvery("count", in: [0, 1, 2, 4, 10, 100, 1000]) { count in
      withLifetimeTracking { tracker in
        var set = RigidSet<LifetimeTracked<Int>>(capacity: count)
        for i in 0 ..< count {
          let instance = tracker.instance(for: i)
          set.insert(instance)
        }
        expectEqual(set.count, count)

        withEvery("i", in: 0 ..< count) { i in
          let dupe = tracker.instance(for: i)
          let removed = set.remove(dupe)
          expectNotNil(removed) {
            expectNotIdentical($0, dupe)
            expectEqual($0.payload, i)
          }
          expectConsistentSet(set)
        }
        expectEqual(set.count, 0)
      }
    }
  }

  func test_indices_after_removals() {
    withEvery("count", in: [1, 10, 28, 100, 200]) { count in
      var s = RigidSet<Int>(capacity: count)
      for i in 0 ..< count {
        s.insert(i)
      }
      withEvery("removed", in: 0 ..< count) { removed in
        var i = s.index(of: removed)!
        expectEqual(s.remove(removed), removed)
        expectFalse(s._isOccupied(i._bucket))

        var seen: Set<Int> = []
        i = s.startIndex
        while i != s.endIndex {
          let span = s.nextSpan(after: &i)
          guard !span.isEmpty else {
            expectFailure("Empty span before the end")
            break
          }
          for j in span.indices {
            seen.insert(span[j])
          }
        }
        expectEqual(seen, Set(removed + 1 ..< count))
      }
    }
  }

  func test_removeAll() {
    withEvery("count", in: [0, 1, 2, 4, 10, 100, 1000]) { count in
      withLifetimeTracking { tracker in
        var set = RigidSet<LifetimeTracked<Int>>(capacity: count)
        for i in 0 ..< count {
          let instance = tracker.instance(for: i)
          set.insert(instance)
        }
        expectEqual(set.count, count)

        set.removeAll()
        expectEqual(set.count, 0)
        expectEqual(set.capacity, count)
        expectConsistentSet(set)
      }
    }
  }

  func test_insert_exercise() {
    // Exercise insertions with lots of distinct hash layouts
    withEvery("seed", in: 0 ..< 10_000) { seed in
      withEvery("scale", in: _HTable.minimumScale ..< _HTable.minimumScale + 3) { scale in
        let count = _HTable.maximumCapacity(forScale: scale)
        var set = RigidSet<Pair>(capacity: count)
        for i in 0 ..< count {
          set.insert(Pair(seed, i))
          expectConsistentSet(set)
        }
        expectEqual(set.count, count)

        withEvery("i", in: 0 ..< count) { i in
          expectTrue(set.contains(Pair(seed, i)))
        }
      }
    }
  }

  func test_remove_exercise() {
    // Exercise removals with lots of distinct hash layouts
    withEvery("seed", in: 0 ..< 10_000) { seed in
      withEvery("scale", in: _HTable.minimumScale ..< _HTable.minimumScale + 3) { scale in
        let count = _HTable.maximumCapacity(forScale: scale)
        var set = RigidSet<Pair>(capacity: count)
        for i in 0 ..< count {
          set.insert(Pair(seed, i))
        }
        expectEqual(set.count, count)

        withEvery("i", in: 0 ..< count) { i in
          let item = Pair(seed, i)
          let removed = set.remove(item)
          expectNotNil(removed) {
            expectEqual($0, item)
          }
          expectConsistentSet(set)
        }
        expectEqual(set.count, 0)
      }
    }
  }

  func test_churn_full() {
    // Repeatedly remove and insert items in a full table. This builds up
    // tombstones, which exercises in-place rehashing.
    var rehashCount = 0
    withEvery("seed", in: 0 ..< 200) { seed in
      withEvery("scale", in: _HTable.minimumScale ..< _HTable.minimumScale + 4) { scale in
        let count = _HTable.maximumCapacity(forScale: scale)
        var set = RigidSet<Pair>(capacity: count)
        for i in 0 ..< count {
          expectNil(set.insert(Pair(seed, i)))
        }
        withEvery("i", in: 0 ..< 4 * count) { i in
          expectEqual(set.remove(Pair(seed, i)), Pair(seed, i))
          let tombstones = unsafe set._table._tombstoneCount
          expectNil(set.insert(Pair(seed, count + i)))
          if unsafe set._table._tombstoneCount < tombstones - 1 {
            rehashCount += 1
          }
          expectConsistentSet(set)
        }
        expectEqual(set.count, count)
        withEvery("i", in: 0 ..< 5 * count) { i in
          expectEqual(set.contains(Pair(seed, i)), i >= 4 * count)
        }
      }
    }
    expectGreaterThan(rehashCount, 0)
  }

  func test_hashable() {
    let contents: [[Int]] = [[], [0], [1], [0, 1], [1, 0], [0, 1, 2], Array(0 ..< 50)]
    withEvery("i", in: contents.indices) { i in
      withEvery("j", in: contents.indices) { j in
        var a = RigidSet<Int>(capacity: 100)
        for item in contents[i] { a.insert(item) }
        var b = RigidSet<Int>(capacity: contents[j].count)
        for item in contents[j].reversed() { b.insert(item) }
        // FIXME: Use checkHashable when possible
        var goodHash = false
        for seed in 0 ..< 10 {
          var ha = Hasher()
          ha.combine(seed)
          a.hash(into: &ha)
          let hashValueA = ha.finalize()

          var hb = Hasher()
          hb.combine(seed)
          b.hash(into: &hb)
          let hashValueB = hb.finalize()

          if Set(contents[i]) == Set(contents[j]) {
            expectEqual(hashValueA, hashValueB)
            goodHash = true
          } else if hashValueA != hashValueB {
            goodHash = true
          }
        }
        expectTrue(goodHash, "Hashing does not differentiate between inequal containers")
      }
    }
  }

}
#endif
