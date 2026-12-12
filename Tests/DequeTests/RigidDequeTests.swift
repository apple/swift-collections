//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2025 - 2026 Apple Inc. and the Swift project authors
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
import SpanPreview
import DequeModule
import BasicContainers
#endif
import ContainersPreview

/// Check if `left` and `right` contain equal elements in the same order.
@available(SwiftStdlib 5.0, *)
internal func expectRigidDequeContents<
  Element: Equatable,
  C2: Collection<Element>,
>(
  _ left: borrowing RigidDeque<Element>,
  equalTo right: C2,
  _ message: @autoclosure () -> String = "",
  trapping: Bool = false,
  file: StaticString = #filePath,
  line: UInt = #line
) {
  expectRigidDequeContents(
    left,
    equivalentTo: right,
    by: ==,
    message(), trapping: trapping, file: file, line: line)
}

/// Check if `left` and `right` contain equal elements in the same order.
@available(SwiftStdlib 5.0, *)
internal func expectRigidDequeContents<
  E1,
  C2: Collection,
>(
  _ left: borrowing RigidDeque<E1>,
  equivalentTo right: C2,
  by areEquivalent: (borrowing E1, C2.Element) -> Bool,
  _ message: @autoclosure () -> String = "",
  trapping: Bool = false,
  file: StaticString = #filePath,
  line: UInt = #line
) {
  expectRigidDequeContents(
    left,
    equivalentTo: right,
    by: areEquivalent,
    printer: { "\($0)" },
    message(),
    file: file,
    line: line)
}

/// Check if `left` and `right` contain equal elements in the same order.
@available(SwiftStdlib 5.0, *)
internal func expectRigidDequeContents<
  E1: ~Copyable,
  C2: Collection,
>(
  _ left: borrowing RigidDeque<E1>,
  equivalentTo right: C2,
  by areEquivalent: (borrowing E1, C2.Element) -> Bool,
  printer: (borrowing E1) -> String,
  _ message: @autoclosure () -> String = "",
  trapping: Bool = false,
  file: StaticString = #filePath,
  line: UInt = #line
) {
#if compiler(>=6.4) && UnstableContainersPreview
  if #available(SwiftStdlib 6.4, *) {
    expectIterableContents(
      left,
      equivalentTo: right,
      by: areEquivalent,
      printer: printer,
      message(),
      trapping: trapping,
      file: file,
      line: line)
    return
  }
#endif
  var c = 0
  var j = right.startIndex
  for i in 0 ..< left.count {
    expectEquivalent(
      left[i],
      right[j],
      by: areEquivalent,
      printer: printer,
      "offset: \(c) \(message())",
      trapping: trapping,
      file: file, line: line)
    right.formIndex(after: &j)
    c += 1
  }
}

final class RigidDequeTests: CollectionTestCase {
  struct TestError: Error, Equatable {
    let value: Int
    init(_ value: Int) { self.value = value }
  }

  func test_testingSPIs() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        let data = tracker.rigidDeque(with: layout)
        expectEqual(data.deque._startSlot, layout.startSlot)
        expectEqual(data.deque.capacity, layout.capacity)
        expectEqual(data.deque.count, layout.count)
        expectEqual(data.deque.freeCapacity, layout.capacity - layout.count)
        for i in 0 ..< layout.count {
          expectEqual(data.deque[i], data.contents[i])
        }
        expectRigidDequeContents(data.deque, equalTo: data.contents)
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_validate_Container() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        let data = tracker.rigidDeque(with: layout)
        expectEqual(tracker.instances, layout.count)
        checkContainer(data.deque, expectedContents: data.contents)
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_validate_DrainableContainer() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      checkDrainableContainer(count: layout.count) { contents in
        RigidDeque(layout: layout) { contents[$0] }
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_validate_MutableContainer() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        checkMutableContainer(&data.deque, expectedContents: data.contents)
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_validate_PermutableContainer() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        checkPermutableContainer(&data.deque, expectedContents: data.contents)
      }
    }
  }
#endif

  func test_basicProperties() {
    var deque = RigidDeque<Int>(capacity: 10)

    // Empty deque
    expectEqual(deque.isEmpty, true)
    expectEqual(deque.isFull, false)
    expectEqual(deque.count, 0)
    expectEqual(deque.capacity, 10)
    expectEqual(deque.freeCapacity, 10)
    expectEqual(deque.startIndex, 0)
    expectEqual(deque.endIndex, 0)
    expectEqual(deque.indices, 0 ..< 0)

    // Add some elements
    deque.append(1)
    deque.append(2)
    deque.append(3)

    expectEqual(deque.isEmpty, false)
    expectEqual(deque.isFull, false)
    expectEqual(deque.count, 3)
    expectEqual(deque.capacity, 10)
    expectEqual(deque.freeCapacity, 7)
    expectEqual(deque.startIndex, 0)
    expectEqual(deque.endIndex, 3)
    expectEqual(deque.indices, 0 ..< 3)

    // Fill to capacity
    for i in 4...10 {
      deque.append(i)
    }

    expectEqual(deque.isEmpty, false)
    expectEqual(deque.isFull, true)
    expectEqual(deque.count, 10)
    expectEqual(deque.freeCapacity, 0)
    expectEqual(deque.indices, 0 ..< 10)
  }

  func test_subscriptBorrow() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        let data = tracker.rigidDeque(with: layout)
        withEvery("i", in: 0 ..< layout.count) { i in
          expectEqual(data.deque[i], data.contents[i])
        }
      }
    }
  }

#if compiler(>=6.4)
  @available(SwiftStdlib 6.4, *)
  func test_iteration() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        let data = tracker.rigidDeque(with: layout)
        expectEqual(data.deque.underestimatedCount, layout.count)
        var i = 0
        for item in data.deque {
          expectEqual(item, data.contents[i])
          i += 1
        }
        expectEqual(i, layout.count)
      }
    }
  }
#endif

  func test_subscriptMutate() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("i", in: 0 ..< layout.count) { i in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let new = tracker.instance(for: 100)
          data.deque[i] = new
          data.contents[i] = new
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_swapAt() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      withEvery("i", in: 0 ..< layout.count) { i in
        withEvery("j", in: 0 ..< layout.count) { j in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)
            data.deque.swapAt(i, j)
            data.contents.swapAt(i, j)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  func test_setCapacity() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery(
        "newCapacity",
        in: [layout.capacity, layout.count, 2 * layout.capacity] as Set
      ) { newCapacity in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          data.deque.setCapacity(newCapacity)

          expectEqual(data.deque.capacity, newCapacity)
          expectEqual(data.deque.count, layout.count)
          expectEqual(tracker.instances, layout.count)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_reserveCapacity() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery(
        "newCapacity",
        in: [layout.capacity, layout.count, 2 * layout.capacity] as Set
      ) { newCapacity in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          data.deque.reserveCapacity(newCapacity)

          expectEqual(data.deque.capacity, Swift.max(layout.capacity, newCapacity))
          expectEqual(data.deque.count, layout.count)
          expectEqual(tracker.instances, layout.count)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_initWithCapacity() {
    withEvery("capacity", in: [0, 1, 2, 3, 5, 10]) { capacity in
      let deque = RigidDeque<Int>(capacity: capacity)
      expectEqual(deque.capacity, capacity)
      expectEqual(deque.count, 0)
      expectEqual(deque.freeCapacity, capacity)
      if capacity == 0 {
        unsafe expectNil(deque._handle._buffer.baseAddress) // No allocations
      }
    }
  }

  func test_initEmpty() {
    let deque = RigidDeque<Int>()
    expectEqual(deque.capacity, 0)
    expectEqual(deque.count, 0)
    expectEqual(deque.freeCapacity, 0)
    unsafe expectNil(deque._handle._buffer.baseAddress) // No allocations
  }

  func test_initWithClosure_Full() {
    withEvery("capacity", in: 0 ..< 10) { capacity in
      withLifetimeTracking { tracker in
        let deque = RigidDeque(capacity: capacity) { span in
          for i in 0 ..< capacity {
            span.append(tracker.structInstance(for: i))
          }
        }
        expectEqual(deque.count, capacity)
        expectEqual(deque.capacity, capacity)
        withEvery("i", in: 0 ..< capacity) { i in
          expectEqual(deque[i].payload, i)
        }

        expectEqual(tracker.instances, capacity)
        _ = consume deque
        expectEqual(tracker.instances, 0)
      }
    }
  }

  func test_initWithClosure_Partial() {
    withEvery("capacity", in: 0 ..< 10) { capacity in
      withEvery("count", in: [0, capacity / 2, max(capacity - 1, 0)] as Set) { count in
        withLifetimeTracking { tracker in
          let deque = RigidDeque(capacity: capacity) { span in
            for i in 0 ..< count {
              span.append(tracker.structInstance(for: i))
            }
          }
          expectEqual(deque.count, count)
          expectEqual(deque.capacity, capacity)
          withEvery("i", in: 0 ..< count) { i in
            expectEqual(deque[i].payload, i)
          }

          expectEqual(tracker.instances, count)
          _ = consume deque
          expectEqual(tracker.instances, 0)
        }
      }
    }
  }

  func test_initWithClosure_Failing() {
    withEvery("capacity", in: 1 ..< 10 as Range<Int>) { capacity -> Void in
      withEvery("count", in: [0, capacity / 2, max(capacity - 1, 0)] as Set) { count -> Void in
        withLifetimeTracking { tracker -> Void in
          expectThrows { () throws(TestError) -> Void in
            let deque = try RigidDeque<LifetimeTrackedStruct<Int>>(
              capacity: capacity
            ) { span throws(TestError) -> Void in
              for i in 0 ..< count {
                span.append(tracker.structInstance(for: i))
              }
              expectEqual(tracker.instances, count)
              throw TestError(42)
            }
            expectEqual(deque.count, count)
          }
          errorHandler: { error in
            expectEqual(error.value, 42)
          }
        }
      }
    }
  }

  func test_init_consumingUniqueDeque() {
    withLifetimeTracking { tracker in
      let ud = UniqueDeque(copying: tracker.instances(for: 0 ..< 10))
      expectEqual(ud.count, 10)
      expectEqual(tracker.instances, 10)
      let buffer = unsafe ud._storage._handle._buffer
      unsafe expectNotNil(buffer.baseAddress)

      let rd = RigidDeque(consuming: ud)
      expectEqual(rd.count, 10)
      expectEqual(tracker.instances, 10)
      unsafe expectEqual(rd._handle._buffer.baseAddress, buffer.baseAddress)

      _ = consume rd
      expectEqual(tracker.instances, 0)
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_initFromProducer() {
    withEvery("count", in: 0 ..< 10) { count in
      withEvery("capacity", in: [count, count + 1, 2 * count] as Set) { capacity in
        withLifetimeTracking { tracker in
          var invocations = 0
          let producer = CustomProducer<LifetimeTrackedStruct<Int>, Never> { offset in
            guard offset < count else { return nil }
            invocations += 1
            return tracker.structInstance(for: offset)
          }

          let deque = RigidDeque(capacity: capacity, from: producer)
          expectEqual(invocations, count)
          expectEqual(deque.count, count)
          expectEqual(tracker.instances, count)

          for i in 0 ..< count {
            expectEqual(deque[i].payload, i)
          }
        }
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_initFromThrowingProducer() {
    withEvery("count", in: 0 ..< 10) { (count: Int) in
      withLifetimeTracking { tracker in
        var invocations = 0
        expectThrows { () throws(TestError) in
          let producer = CustomProducer<LifetimeTrackedStruct<Int>, TestError>
          { offset throws(TestError) in
            if offset >= count {
              throw TestError(42)
            }
            invocations += 1
            return tracker.structInstance(for: offset)
          }

          let _ = try RigidDeque(capacity: count + 10, from: producer)
        }
        errorHandler: { error in
          expectEqual(error.value, 42)
        }
        expectEqual(invocations, count)
      }
    }
  }
#endif

  func test_initRepeatingValue() {
    withEvery("c", in: 0 ..< 10) { c in
      withLifetimeTracking { tracker in
        let deque = RigidDeque(repeating: LifetimeTracked(42, for: tracker), count: c)
        expectEqual(deque.count, c)
        expectEqual(deque.capacity, c)
        withEvery("i", in: 0 ..< c) { i in
          expectEqual(deque[i].payload, 42)
        }
        expectEqual(tracker.instances, c == 0 ? 0 : 1)
        _ = consume deque
        expectEqual(tracker.instances, 0)
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_initCopyingBorrowingSequence() {
    withEvery("c", in: 0 ..< 10) { c in
      withEvery("capacity", in: [c, c + 1]) { capacity in
        withLifetimeTracking { tracker in
          let values = RigidArray(copying: tracker.instances(for: 0 ..< c))
          let deque = RigidDeque(capacity: capacity, copying: values)

          expectEqual(deque.count, c)
          expectEqual(deque.capacity, capacity)
          expectIterablePayloads(deque, equalTo: 0 ..< c)

          expectEqual(tracker.instances, c)
          _ = consume values
          expectEqual(tracker.instances, c)
          _ = consume deque
          expectEqual(tracker.instances, 0)
        }
      }
    }
  }
#endif

  func test_initCopyingSequence() {
    withEvery("c", in: 0 ..< 10) { c in
      withEvery("capacity", in: [c, c + 1]) { capacity in
        withLifetimeTracking { tracker in
          let values = tracker.instances(for: 0 ..< c)
          let contents = MinimalSequence(
            elements: values,
            underestimatedCount: .value(0))

          let deque = RigidDeque(capacity: capacity, copying: contents)

          expectEqual(deque.count, c)
          expectEqual(deque.capacity, capacity)
          expectRigidDequeContents(deque, equalTo: values)

          expectEqual(tracker.instances, c)
          _ = consume values
          _ = consume contents
          expectEqual(tracker.instances, c)
          _ = consume deque
          expectEqual(tracker.instances, 0)
        }
      }
    }
  }

  func test_initCopyingCollection() {
    withEvery("c", in: 0 ..< 10) { c in
      withEvery("capacity", in: [c, c + 1]) { capacity in
        withLifetimeTracking { tracker in
          let values = tracker.instances(for: 0 ..< c)
          let contents = MinimalCollection(values)

          let deque = RigidDeque(capacity: capacity, copying: contents)

          expectEqual(deque.count, c)
          expectEqual(deque.capacity, capacity)
          expectRigidDequeContents(deque, equalTo: values)

          expectEqual(tracker.instances, c)
          _ = consume values
          _ = consume contents
          expectEqual(tracker.instances, c)
          _ = consume deque
          expectEqual(tracker.instances, 0)
        }
      }
    }
  }

  func test_initCopyingRange_classic() {
    // With a deployment target <6.2, this tests the Collection initializer
    withEvery("c", in: 0 ..< 10) { c in
      withEvery("capacity", in: [c, c + 1]) { capacity in
        let deque = RigidDeque(capacity: capacity, copying: 0 ..< c)

        expectEqual(deque.count, c)
        expectEqual(deque.capacity, capacity)
        expectRigidDequeContents(deque, equalTo: 0 ..< c)
      }
    }
  }

  @available(SwiftStdlib 6.2, *)
  func test_initCopyingRange_modern() {
    // With a deployment target >=6.2, this tests the BorrowingSequence initializer
    withEvery("c", in: 0 ..< 10) { c in
      withEvery("capacity", in: [c, c + 1]) { capacity in
        let deque = RigidDeque(capacity: capacity, copying: 0 ..< c)

        expectEqual(deque.count, c)
        expectEqual(deque.capacity, capacity)
        expectRigidDequeContents(deque, equalTo: 0 ..< c)
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_nextSpan_after() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      let d = RigidDeque(layout: layout)
      withEvery("i", in: 0 ... layout.count) { i in
        var expected = layout.count
        if let w = layout.wrapIndex, i < w {
          expected = w
        }

        var actual = i
        let span = d.nextSpan(after: &actual)
        expectGreaterThanOrEqual(actual, i)
        expectEqual(span.count, actual - i)
        expectEqual(span.isEmpty, i == layout.count)
        expectEqual(actual, expected)
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_nextSpan_after_maxCount() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery(
          "maxCount",
          in: ([1, 2, layout.count / 2, layout.count, Int.max] as Set).filter { $0 > 0 }
        ) { maxCount in
          // Note: `d` is created here rather than captured from an outer
          // scope to work around rdar://194646603.
          let d = RigidDeque(layout: layout)
          var expected = i + Swift.min(maxCount, layout.count - i)
          if let w = layout.wrapIndex, i < w, expected >= w {
            expected = w
          }

          var actual = i
          let span = d.nextSpan(after: &actual, maxCount: maxCount)
          expectGreaterThanOrEqual(actual, i)
          expectLessThanOrEqual(span.count, maxCount)
          expectEqual(span.count, actual - i)
          expectEqual(span.isEmpty, i == layout.count)
          expectEqual(actual, expected)
        }
      }
    }
  }
#endif

  @available(SwiftStdlib 6.4, *)
  func test_nextSpan_after_maxCount_limitedBy() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      let d = RigidDeque(layout: layout)
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery(
          "maxCount",
          in: ([1, 2, layout.count / 2, layout.count, Int.max] as Set).filter { $0 > 0 }
        ) { maxCount in
          withEvery("limit", in: 0 ... layout.count) { limit in
            var expected = i + Swift.min(maxCount, layout.count - i)
            if limit >= i {
              expected = Swift.min(limit, expected)
            }
            if let w = layout.wrapIndex, i < w, expected >= w {
              expected = w
            }

            var actual = i
            let span = d.nextSpan(after: &actual, maxCount: maxCount, limitedBy: limit)
            expectGreaterThanOrEqual(actual, i)
            expectLessThanOrEqual(span.count, maxCount)
            expectEqual(span.count, actual - i)
            expectEqual(span.isEmpty, i == layout.count || i == limit)
            expectEqual(actual, expected)
          }
        }
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_spanBoundary_before() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      let d = RigidDeque(layout: layout)
      withEvery("i", in: 0 ... layout.count) { i in
        let r = d.spanBoundary(before: i)
        expectGreaterThanOrEqual(r.distance, 0)
        expectEqual(r.distance, i - r.index)
        expectEqual(r.distance == 0, i == 0)
        if let w = layout.wrapIndex, i > w {
          expectEqual(r.index, w)
        } else {
          expectEqual(r.index, 0)
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_spanBoundary_before_maxDistance() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      let d = RigidDeque(layout: layout)
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery(
          "maxDistance",
          in: ([1, 2, layout.count / 2, layout.count, Int.max] as Set).filter { $0 > 0 }
        ) { maxDistance in
          let r = d.spanBoundary(before: i, maxDistance: maxDistance)
          expectGreaterThanOrEqual(r.distance, 0)
          expectLessThanOrEqual(r.distance, maxDistance)
          expectEqual(r.distance, i - r.index)
          expectEqual(r.distance == 0, i == 0)
          let j = Swift.max(i - maxDistance, 0)
          if let w = layout.wrapIndex, i > w, j <= w {
            expectEqual(r.index, w)
          } else {
            expectEqual(r.index, j)
          }
        }
      }
    }
  }
#endif

  @available(SwiftStdlib 6.4, *)
  func test_spanBoundary_before_maxDistance_limitedBy() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      let d = RigidDeque(layout: layout)
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery(
          "maxDistance",
          in: ([1, 2, layout.count / 2, layout.count, Int.max] as Set).filter { $0 > 0 }
        ) { maxDistance in
          withEvery("limit", in: 0 ... layout.count) { limit in
            let r = d.spanBoundary(
              before: i,
              maxDistance: maxDistance,
              limitedBy: limit)
            expectGreaterThanOrEqual(r.distance, 0)
            expectLessThanOrEqual(r.distance, maxDistance)
            expectEqual(r.distance, i - r.index)
            expectEqual(r.distance == 0, i == 0 || i == limit)
            var j = Swift.max(i - maxDistance, 0)
            if limit <= i {
              j = Swift.max(limit, j)
            }
            if let w = layout.wrapIndex, i > w, j <= w {
              expectEqual(r.index, w)
            } else {
              expectEqual(r.index, j)
            }
          }
        }
      }
    }
  }

  func test_popFirst() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let expected = data.contents[...].popFirst()
        let actual = data.deque.popFirst()
        expectEqual(actual, expected)
        expectRigidDequeContents(data.deque, equalTo: data.contents)
      }
    }
  }

  func test_popLast() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let expected = data.contents[...].popLast()
        let actual = data.deque.popLast()
        expectEqual(actual, expected)
        expectRigidDequeContents(data.deque, equalTo: data.contents)
      }
    }
  }

  func test_prepend() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let extra = tracker.instance(for: layout.count)
        guard !data.deque.isFull else { return }
        data.contents.insert(extra, at: 0)
        data.deque.prepend(extra)
        expectRigidDequeContents(data.deque, equalTo: data.contents)
      }
    }
  }

  func test_append() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let extra = tracker.instance(for: layout.count)
        guard !data.deque.isFull else { return }
        data.contents.append(extra)
        data.deque.append(extra)
        expectRigidDequeContents(data.deque, equalTo: data.contents)
      }
    }
  }

  func test_pushFirst() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let extra = tracker.instance(for: layout.count)

        let result = data.deque.pushFirst(extra)

        if layout.count == layout.capacity {
          expectEqual(result, extra)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        } else {
          data.contents.insert(extra, at: 0)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_pushLast() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let extra = tracker.instance(for: layout.count)

        let result = data.deque.pushLast(extra)

        if layout.count == layout.capacity {
          expectEqual(result, extra)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        } else {
          data.contents.insert(extra, at: data.contents.count)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_prepend_initializingWith_full() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("prependCount", in: 0 ..< layout.freeCapacity) { prependCount in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          let extras = tracker.instances(for: layout.count ..< layout.count + prependCount)

          data.contents.insert(contentsOf: extras, at: 0)

          var i = 0
          data.deque.prepend(addingCount: prependCount) { target in
            while !target.isFull {
              target.append(extras[i])
              i += 1
            }
          }

          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_append_initializingWith_full() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("prependCount", in: 0 ..< layout.freeCapacity) { prependCount in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          let extras = tracker.instances(for: layout.count ..< layout.count + prependCount)

          data.contents.append(contentsOf: extras)

          var i = 0
          data.deque.append(addingCount: prependCount) { target in
            while !target.isFull {
              target.append(extras[i])
              i += 1
            }
          }

          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_prepend_initializingWith_partial() {
    withEveryDeque("layout", ofCapacities: [1, 2, 3, 5, 10]) { layout in
      withEvery("prependCount", in: 0 ..< layout.freeCapacity) { prependCount in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          let extras = tracker.instances(for: layout.count ..< layout.count + prependCount)

          data.contents.insert(contentsOf: extras, at: 0)

          var i = 0
          data.deque.prepend(addingCount: layout.freeCapacity) { target in
            while !target.isFull, i < prependCount {
              target.append(extras[i])
              i += 1
            }
          }
          expectEqual(i, extras.count)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_append_initializingWith_partial() {
    withEveryDeque("layout", ofCapacities: [1, 2, 3, 5, 10]) { layout in
      withEvery("prependCount", in: 0 ..< layout.freeCapacity) { prependCount in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          let extras = tracker.instances(for: layout.count ..< layout.count + prependCount)

          data.contents.append(contentsOf: extras)

          var i = 0
          data.deque.append(addingCount: layout.freeCapacity) { target in
            while !target.isFull, i < prependCount {
              target.append(extras[i])
              i += 1
            }
          }
          expectEqual(i, extras.count)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_prepend_initializingWith_failing() {
    withEveryDeque("layout", ofCapacities: [1, 2, 3, 5, 10]) { layout in
      if layout.freeCapacity == 0 { return }
      withEvery("prependCount", in: 0 ..< layout.freeCapacity) { prependCount in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          let extras = tracker.instances(for: layout.count ..< layout.count + prependCount)

          data.contents.insert(contentsOf: extras, at: 0)

          expectThrows { () throws(TestError) in
            var i = 0
            try data.deque.prepend(
              addingCount: layout.freeCapacity
            ) { target throws(TestError) in
              while !target.isFull, i < prependCount {
                target.append(extras[i])
                i += 1
              }
              if i == prependCount {
                throw TestError(42)
              }
            }
          }
          errorHandler: { error in
            expectEqual(error.value, 42)
          }
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }


  func test_append_initializingWith_failing() {
    withEveryDeque("layout", ofCapacities: [1, 2, 3, 5, 10]) { layout in
      if layout.freeCapacity == 0 { return }
      withEvery("prependCount", in: 0 ..< layout.freeCapacity) { prependCount in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          let extras = tracker.instances(for: layout.count ..< layout.count + prependCount)

          data.contents.append(contentsOf: extras)

          expectThrows { () throws(TestError) in
            var i = 0
            try data.deque.append(
              addingCount: layout.freeCapacity
            ) { target throws(TestError) in
              while !target.isFull, i < prependCount {
                target.append(extras[i])
                i += 1
              }
              if i == prependCount {
                throw TestError(42)
              }
            }
          }
          errorHandler: { error in
            expectEqual(error.value, 42)
          }
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_prepend_Producer_full() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      withEvery("producerSize", in: 0 ..< 6) { producerSize in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          var extras = tracker.instances(for: 0 ..< producerSize)

          data.contents.insert(contentsOf: extras.prefix(layout.freeCapacity), at: 0)

          var producer = CustomProducer<LifetimeTracked<Int>, Never> { offset in
            guard !extras.isEmpty else { return nil }
            return extras.removeFirst()
          }

          data.deque.prepend(addingCount: layout.freeCapacity, from: &producer)
          expectEqual(extras.count, max(0, producerSize - layout.freeCapacity))
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_append_Producer_full() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      withEvery("producerSize", in: 0 ..< layout.freeCapacity) { producerSize in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          var extras = tracker.instances(for: 0 ..< producerSize)

          data.contents.append(contentsOf: extras)

          var producer = CustomProducer<LifetimeTracked<Int>, Never> { offset in
            guard !extras.isEmpty else { return nil }
            return extras.removeFirst()
          }

          data.deque.append(addingCount: extras.count, from: &producer)
          expectEqual(extras.count, max(0, producerSize - layout.freeCapacity))
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_prepend_Producer_failing() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      guard layout.freeCapacity > 0 else { return }
      withEvery("producerSize", in: 0 ..< layout.freeCapacity - 1) { producerSize in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          var extras = tracker.instances(for: 0 ..< producerSize)

          data.contents.insert(contentsOf: extras, at: 0)

          var producer = CustomProducer<LifetimeTracked<Int>, TestError> { offset throws(TestError) in
            guard !extras.isEmpty else { throw TestError(23) }
            return extras.removeFirst()
          }
          expectThrows { () throws(TestError) in
            try data.deque.prepend(addingCount: layout.freeCapacity, from: &producer)
          }
          errorHandler: { error in
            expectEqual(error.value, 23)
          }
          expectEqual(extras.count, 0)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_append_Producer_failing() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      guard layout.freeCapacity > 0 else { return }
      withEvery("producerSize", in: 0 ..< layout.freeCapacity - 1) { producerSize in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)

          var extras = tracker.instances(for: 0 ..< producerSize)

          data.contents.append(contentsOf: extras)

          var producer = CustomProducer<LifetimeTracked<Int>, TestError> { offset throws(TestError) in
            guard !extras.isEmpty else { throw TestError(23) }
            return extras.removeFirst()
          }

          expectThrows { () throws(TestError) in
            try data.deque.append(addingCount: layout.freeCapacity, from: &producer)
          }
          errorHandler: { error in
            expectEqual(error.value, 23)
          }
          expectEqual(extras.count, 0)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }
#endif

  func test_prepend_MinimalSequence() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withEvery("underestimatedCount", in: [UnderestimatedCountBehavior.precise, .half, .value(min(1, c))]) { underestimatedCount in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)
            let extras = tracker.instances(for: layout.count ..< layout.count + c)
            let sequence = MinimalSequence(elements: extras, underestimatedCount: underestimatedCount)
            data.contents.insert(contentsOf: extras, at: 0)
            data.deque.prepend(copying: sequence)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  func test_append_MinimalSequence() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withEvery("underestimatedCount", in: [UnderestimatedCountBehavior.precise, .half, .value(min(1, c))]) { underestimatedCount in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)
            let extras = tracker.instances(for: layout.count ..< layout.count + c)
            let sequence = MinimalSequence(elements: extras, underestimatedCount: underestimatedCount)
            data.contents.append(contentsOf: extras)
            data.deque.append(copying: sequence)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  func test_prepend_MinimalCollection() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let extra = tracker.instances(for: layout.count ..< layout.count + c)
          let minimal = MinimalCollection(extra)
          data.contents.insert(contentsOf: extra, at: 0)
          data.deque.prepend(copying: minimal)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_append_MinimalCollection() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let extra = tracker.instances(for: layout.count ..< layout.count + c)
          let minimal = MinimalCollection(extra)
          data.contents.append(contentsOf: extra)
          data.deque.append(copying: minimal)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_prepend_ContiguousArray_asCollection() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let extraRange = layout.count ..< layout.count + c
          let extra = ContiguousArray(tracker.instances(for: extraRange))
          data.contents.insert(contentsOf: extra, at: 0)
          data.deque.prepend(copying: extra)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_append_ContiguousArray_asCollection() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let extraRange = layout.count ..< layout.count + c
          let extra = ContiguousArray(tracker.instances(for: extraRange))
          data.contents.append(contentsOf: extra)
          data.deque.append(copying: extra)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_prepend_ContiguousArray_asSequence() {
    // This calls the Sequence-based `Deque.prepend` overload, even if
    // `elements` happens to be of a Collection type.
    func prependSequence<S: Sequence>(
      contentsOf elements: S,
      to deque: inout RigidDeque<S.Element>
    ) {
      deque.prepend(copying: elements)
    }

    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let extraRange = layout.count ..< layout.count + c
          let extra = ContiguousArray(tracker.instances(for: extraRange))
          data.contents.insert(contentsOf: extra, at: 0)
          prependSequence(contentsOf: extra, to: &data.deque)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_append_ContiguousArray_asSequence() {
    // This calls the Sequence-based `Deque.append` overload, even if
    // `elements` happens to be of a Collection type.
    func appendSequence<S: Sequence>(
      contentsOf elements: S,
      to deque: inout RigidDeque<S.Element>
    ) {
      deque.append(copying: elements)
    }

    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let extraRange = layout.count ..< layout.count + c
          let extra = ContiguousArray(tracker.instances(for: extraRange))
          data.contents.append(contentsOf: extra)
          appendSequence(contentsOf: extra, to: &data.deque)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_prepend_copying_StaccatoContainer() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("count", in: 0 ... layout.freeCapacity) { count in
        withEvery("spanCounts", in: [
          [1],
          [1, 2, 3],
          [3, 5, 7],
          [Int.max],
        ] as [[Int]]) { spanCounts in
          var expected = Array(layout.valueRange)
          expected.insert(contentsOf: layout.count ..< layout.count + count, at: 0)

          var actual = RigidDeque(layout: layout)
          let additions = StaccatoContainer(count: count, spanCounts: spanCounts) {
            layout.count + $0
          }
          actual.prepend(copying: additions)

          expectRigidDequeContents(actual, equalTo: expected)
        }
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_prepend_copying_ThrowingIterable() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("count", in: 0 ... layout.freeCapacity) { count in
        withEvery("chunkSize", in: [1, 2, 3]) { chunkSize in
          var expected = Array(layout.valueRange)
          expected.insert(contentsOf: layout.count ..< layout.count + count, at: 0)

          var actual = RigidDeque(layout: layout)
          let source = CustomIterable<Int, TestError>(
            chunkSize: chunkSize
          ) { offset throws(TestError) in
            guard offset < count else { throw TestError(23) }
            return layout.count + offset
          }
          expectThrows { () throws(TestError) in
            try actual.prepend(copying: source)
          }
          errorHandler: { error in
            expectEqual(error.value, 23)
          }
          expectRigidDequeContents(actual, equalTo: expected)
        }
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_prepend_copying_ThrowingIterableSequence() {
    func prependFromIterableSequence<S: Iterable & Sequence>(
      _ source: borrowing S,
      to deque: inout RigidDeque<S.Element>
    ) throws(S.Failure) where S.Element == Int {
      try deque.prepend(copying: source)
    }

    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("count", in: 0 ... layout.freeCapacity) { count in
        var expected = Array(layout.valueRange)
        expected.insert(contentsOf: layout.count ..< layout.count + count, at: 0)

        var actual = RigidDeque(layout: layout)
        let source = ThrowingIterableSequence(
          items: Array(layout.count ..< layout.count + count))
        expectThrows { () throws(ThrowingIterableSequenceError) in
          try prependFromIterableSequence(source, to: &actual)
        }
        errorHandler: { _ in }
        expectRigidDequeContents(actual, equalTo: expected)
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_append_copying_StaccatoContainer() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("count", in: 0 ... layout.freeCapacity) { count in
        withEvery("spanCounts", in: [
          [1],
          [1, 2, 3],
          [3, 5, 7],
          [Int.max],
        ] as [[Int]]) { spanCounts in
          var expected = Array(layout.valueRange)
          expected.append(contentsOf: layout.count ..< layout.count + count)

          var actual = RigidDeque(layout: layout)
          let additions = StaccatoContainer(count: count, spanCounts: spanCounts) {
            layout.count + $0
          }
          actual.append(copying: additions)

          expectRigidDequeContents(actual, equalTo: expected)
        }
      }
    }
  }
#endif

  func test_insert() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("offset", in: 0 ... layout.count) { offset in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let extra = tracker.instance(for: layout.count)
          guard !data.deque.isFull else { return }
          data.contents.insert(extra, at: offset)
          data.deque.insert(extra, at: offset)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_imsert_initializingWith_full() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)

            let extras = tracker.instances(for: layout.count ..< layout.count + c)

            data.contents.insert(contentsOf: extras, at: i)

            var j = 0
            data.deque.insert(addingCount: c, at: i) { target in
              expectLessThanOrEqual(target.count, extras.count - j)
              while !target.isFull {
                target.append(extras[j])
                j += 1
              }
            }
            expectEqual(j, extras.count)

            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  func test_insert_initializingWith_partial() {
    withEveryDeque("layout", ofCapacities: [1, 2, 3, 5, 10]) { layout in
      guard layout.freeCapacity > 0 else { return }
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity - 1) { c in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)

            let extras = tracker.instances(for: layout.count ..< layout.count + c)

            data.contents.insert(contentsOf: extras, at: i)

            var j = 0
            data.deque.insert(addingCount: layout.freeCapacity, at: i) { target in
              while !target.isFull, j < c {
                target.append(extras[j])
                j += 1
              }
            }
            expectEqual(j, extras.count)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  func test_insert_initializingWith_failing() {
    withEveryDeque("layout", ofCapacities: [1, 2, 3, 5, 10]) { layout in
      if layout.freeCapacity == 0 { return }
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity - 1) { c in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)

            let extras = tracker.instances(for: layout.count ..< layout.count + c)

            data.contents.insert(contentsOf: extras, at: i)

            expectThrows { () throws(TestError) in
              var j = 0
              try data.deque.insert(
                addingCount: layout.freeCapacity,
                at: i
              ) { target throws(TestError) in
                while !target.isFull, j < c {
                  target.append(extras[j])
                  j += 1
                }
                if j == c {
                  throw TestError(42)
                }
              }
            }
            errorHandler: { error in
              expectEqual(error.value, 42)
            }
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_insert_fromProducer() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< 6) { c in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)

            var extras = tracker.instances(for: 0 ..< c)

            data.contents.insert(
              contentsOf: extras.prefix(layout.freeCapacity),
              at: i)

            var producer = CustomProducer<LifetimeTracked<Int>, Never> { offset in
              guard !extras.isEmpty else { return nil }
              return extras.removeFirst()
            }

            data.deque.insert(
              addingCount: layout.freeCapacity,
              from: &producer,
              at: i)
            expectEqual(extras.count, max(0, c - layout.freeCapacity))
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_insert_fromProducer_failing() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5]) { layout in
      guard layout.freeCapacity > 0 else { return }
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity - 1) { c in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)

            var extras = tracker.instances(for: 0 ..< c)

            data.contents.insert(contentsOf: extras, at: i)

            var producer = CustomProducer<LifetimeTracked<Int>, TestError> { offset throws(TestError) in
              guard !extras.isEmpty else { throw TestError(23) }
              return extras.removeFirst()
            }

            expectThrows { () throws(TestError) in
              try data.deque.insert(
                addingCount: layout.freeCapacity,
                from: &producer,
                at: i)
            }
            errorHandler: { error in
              expectEqual(error.value, 23)
            }
            expectEqual(extras.count, 0)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }
#endif

  func test_insert_MinimalCollection() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity) { c in
          withEvery("isContiguous", in: [false, true]) { isContiguous in
            withLifetimeTracking { tracker in
              var data = tracker.rigidDeque(with: layout)
              let extras = tracker.instances(
                for: layout.count ..< layout.count + c)
              let collection = MinimalCollection(
                extras,
                isContiguous: isContiguous)
              data.contents.insert(contentsOf: extras, at: i)
              data.deque.insert(copying: collection, at: i)
              expectRigidDequeContents(data.deque, equalTo: data.contents)
            }
          }
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_insert_RigidArray() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)
            let extras = tracker.instances(
              for: layout.count ..< layout.count + c)
            data.contents.insert(contentsOf: extras, at: i)

            let array = RigidArray(copying: extras)
            data.deque.insert(copying: array, at: i)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }
#endif

  func test_replace_addingCount_full() {
    withEveryDeque("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 0 ..< subrange.count + layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            var a = tracker.rigidDeque(with: layout).consume()

            var i = 0
            a.replaceSubrange(subrange, addingCount: c) { target in
              while !target.isFull {
                target.append(tracker.instance(for: layout.count + i))
                i += 1
              }
            }
            expectEqual(i, c)

            var expected = Array(0 ..< layout.count)
            expected.replaceSubrange(
              subrange,
              with: layout.count ..< layout.count + c)

            expectRigidDequeContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
          }
        }
      }
    }
  }

  func test_replace_addingCount_partial() {
    withEveryDeque("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        guard layout.freeCapacity - subrange.count > 0 else { return }
        withEvery("c", in: 1 ..< subrange.count + layout.freeCapacity) { c in
          withEvery("n", in: 0 ..< c - 1) { n in
            withLifetimeTracking { tracker in
              var a = tracker.rigidDeque(with: layout).consume()

              var i = 0
              a.replaceSubrange(subrange, addingCount: c) { target in
                while !target.isFull, i < n {
                  target.append(tracker.instance(for: layout.count + i))
                  i += 1
                }
              }
              expectEqual(i, n)

              var expected = Array(0 ..< layout.count)
              expected.replaceSubrange(
                subrange,
                with: layout.count ..< layout.count + n)

              expectRigidDequeContents(
                a,
                equivalentTo: expected,
                by: { $0.payload == $1 },
                printer: { "\($0.payload)" })
            }
          }
        }
      }
    }
  }

#if UnstableContainersPreview
  func test_replace_consuming_addingCount_full() {
    withEveryDeque("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 0 ..< subrange.count + layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            var a = tracker.rigidDeque(with: layout).consume()

            var i = subrange.lowerBound
            var j = 0
            a.replaceSubrange(
              subrange,
              consumingWith: { source in
                expectFalse(source.isEmpty)
                while let next = source.popFirst() {
                  expectEqual(next.payload, i)
                  i += 1
                }
              },
              addingCount: c,
              initializingWith: { target in
                expectEqual(i, subrange.upperBound)
                while !target.isFull {
                  target.append(tracker.instance(for: layout.count + j))
                  j += 1
                }
              })
            expectEqual(i, subrange.upperBound)
            expectEqual(j, c)

            var expected = Array(0 ..< layout.count)
            expected.replaceSubrange(
              subrange,
              with: layout.count ..< layout.count + c)

            expectRigidDequeContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
          }
        }
      }
    }
  }
#endif

#if UnstableContainersPreview
  func test_replace_consuming_addingCount_partial() {
    withEveryDeque("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        guard layout.freeCapacity - subrange.count > 0 else { return }
        withEvery("c", in: 1 ..< subrange.count + layout.freeCapacity) { c in
          withEvery("n", in: 0 ..< c - 1) { n in
            withLifetimeTracking { tracker in
              var a = tracker.rigidDeque(with: layout).consume()

              var i = subrange.lowerBound
              var j = 0
              a.replaceSubrange(
                subrange,
                consumingWith: { source in
                  expectFalse(source.isEmpty)
                  while let next = source.popFirst() {
                    expectEqual(next.payload, i)
                    i += 1
                  }
                },
                addingCount: c,
                initializingWith: { target in
                  expectEqual(i, subrange.upperBound)
                  while !target.isFull, j < n {
                    target.append(tracker.instance(for: layout.count + j))
                    j += 1
                  }
                })
              expectEqual(i, subrange.upperBound)
              expectEqual(j, n)

              var expected = Array(0 ..< layout.count)
              expected.replaceSubrange(
                subrange,
                with: layout.count ..< layout.count + n)

              expectRigidDequeContents(
                a,
                equivalentTo: expected,
                by: { $0.payload == $1 },
                printer: { "\($0.payload)" })
            }
          }
        }
      }
    }
  }
#endif

  func test_removeOne() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("offset", in: 0 ..< layout.count) { offset in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          let expected = data.contents.remove(at: offset)
          let actual = data.deque.remove(at: offset)
          expectEqual(actual, expected)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_removeSubrange() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEveryRange("range", in: 0 ..< layout.count) { range in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          data.contents.removeSubrange(range)
          data.deque.removeSubrange(range)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_removeLast() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      guard layout.count > 0 else { return }
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let expected = data.contents.removeLast()
        let actual = data.deque.removeLast()
        expectEqual(actual, expected)
        expectRigidDequeContents(data.deque, equalTo: data.contents)
      }
    }
  }

  func test_removeLast_many() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      guard layout.count > 0 else { return }
      withEvery("n", in: 0 ... layout.count) { n in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          data.contents.removeLast(n)
          data.deque.removeLast(n)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_removeFirst_one() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      guard layout.count > 0 else { return }
      withLifetimeTracking { tracker in
        var data = tracker.rigidDeque(with: layout)
        let expected = data.contents.removeFirst()
        let actual = data.deque.removeFirst()
        expectEqual(actual, expected)
        expectRigidDequeContents(data.deque, equalTo: data.contents)
      }
    }
  }

  func test_removeFirst_many() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      guard layout.count > 0 else { return }
      withEvery("n", in: 0 ... layout.count) { n in
        withLifetimeTracking { tracker in
          var data = tracker.rigidDeque(with: layout)
          data.contents.removeFirst(n)
          data.deque.removeFirst(n)
          expectRigidDequeContents(data.deque, equalTo: data.contents)
        }
      }
    }
  }

  func test_removeAll_keepingCapacity() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("isShared", in: [false, true]) { isShared in
        guard layout.count > 0 else { return }
        var data: RigidTestData<LifetimeTracked<Int>> = .init(.init(capacity: 0), [])
        withLifetimeTracking { tracker in
          data = tracker.rigidDeque(with: layout)
          data.contents.removeAll(keepingCapacity: true)
          data.deque.removeAll()
          expectEqual(data.deque.count, 0)
          expectEqual(data.deque.capacity, layout.capacity)
        } // All elements must be deinitialized at this point.
        withExtendedLifetime(data.deque) {}
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  func test_consume_subrange() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("from", in: 0 ... layout.count) { from in
        withEvery("to", in: from ... layout.count) { to in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)
            data.deque.consumeSubrange(from ..< to, consumingWith: { _ in })
            data.contents.removeSubrange(from ..< to)
            expectEqual(data.deque.count, data.contents.count)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  func test_nextMutableSpan_maxCount_limitedBy() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("maxCount", in: [1, 2, 3, 5, 100]) { maxCount in
        var deque = RigidDeque(layout: layout)
        var index = deque.startIndex
        var totalSeen = 0
        while index < deque.endIndex {
          let oldIndex = index
          var span = deque.nextMutableSpan(
            after: &index,
            maxCount: maxCount,
            limitedBy: deque.endIndex)
          expectGreaterThan(span.count, 0)
          expectLessThanOrEqual(span.count, maxCount)
          expectEqual(index, oldIndex + span.count)
          // Overwrite each element with its logical position in the deque.
          for i in 0 ..< span.count {
            span[i] = totalSeen + i
          }
          totalSeen += span.count
        }
        expectEqual(totalSeen, layout.count)
        // Confirm the writes landed in the right places.
        for i in 0 ..< deque.count {
          expectEqual(deque[i], i)
        }
      }
    }
  }
#endif

  enum CopySource: CaseIterable {
    case array
    case minimalCollection
    case span
    case unsafeBufferPointer
    case unsafeMutableBufferPointer
  }

  func test_insert_copying() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("index", in: 0 ... layout.count) { index in
        withEvery("c", in: 0 ... layout.freeCapacity) { c in
          withEvery("source", in: CopySource.allCases) { source in
            withLifetimeTracking { tracker in
              var data = tracker.rigidDeque(with: layout)
              var extras = tracker.instances(
                for: layout.count ..< layout.count + c)
              let range: Range<Int>
              switch source {
              case .array:
                range = data.deque.insert(copying: extras, at: index)
              case .minimalCollection:
                range = data.deque.insert(
                  copying: MinimalCollection(extras), at: index)
              case .span:
                let rigid = RigidArray(copying: extras)
                range = data.deque.insert(copying: rigid.span, at: index)
              case .unsafeBufferPointer:
                range = extras.withUnsafeBufferPointer { buffer in
                  unsafe data.deque.insert(copying: buffer, at: index)
                }
              case .unsafeMutableBufferPointer:
                range = extras.withUnsafeMutableBufferPointer { buffer in
                  unsafe data.deque.insert(copying: buffer, at: index)
                }
              }
              data.contents.insert(contentsOf: extras, at: index)
              expectEqual(range, index ..< index + c)
              expectEqual(data.deque.capacity, layout.capacity)
              expectRigidDequeContents(data.deque, equalTo: data.contents)
            }
          }
        }
      }
    }
  }

  func test_replaceSubrange_copying() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 0 ... layout.freeCapacity + subrange.count) { c in
          withEvery("source", in: CopySource.allCases) { source in
            withLifetimeTracking { tracker in
              var data = tracker.rigidDeque(with: layout)
              var extras = tracker.instances(
                for: layout.count ..< layout.count + c)
              let range: Range<Int>
              switch source {
              case .array:
                range = data.deque.replaceSubrange(subrange, copying: extras)
              case .minimalCollection:
                range = data.deque.replaceSubrange(
                  subrange, copying: MinimalCollection(extras))
              case .span:
                let rigid = RigidArray(copying: extras)
                range = data.deque.replaceSubrange(
                  subrange, copying: rigid.span)
              case .unsafeBufferPointer:
                range = extras.withUnsafeBufferPointer { buffer in
                  unsafe data.deque.replaceSubrange(subrange, copying: buffer)
                }
              case .unsafeMutableBufferPointer:
                range = extras.withUnsafeMutableBufferPointer { buffer in
                  unsafe data.deque.replaceSubrange(subrange, copying: buffer)
                }
              }
              data.contents.replaceSubrange(subrange, with: extras)
              expectEqual(range, subrange.lowerBound ..< subrange.lowerBound + c)
              expectEqual(data.deque.capacity, layout.capacity)
              expectRigidDequeContents(data.deque, equalTo: data.contents)
              expectEqual(tracker.instances, layout.count - subrange.count + c)
            }
          }
        }
      }
    }
  }

  func test_append_copying() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ... layout.freeCapacity) { c in
        withEvery("source", in: CopySource.allCases) { source in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)
            var extras = tracker.instances(
              for: layout.count ..< layout.count + c)
            var range: Range<Int>?
            switch source {
            case .array:
              data.deque.append(copying: extras)
            case .minimalCollection:
              data.deque.append(copying: MinimalCollection(extras))
            case .span:
              let rigid = RigidArray(copying: extras)
              range = data.deque.append(copying: rigid.span)
            case .unsafeBufferPointer:
              range = extras.withUnsafeBufferPointer { buffer in
                unsafe data.deque.append(copying: buffer)
              }
            case .unsafeMutableBufferPointer:
              range = extras.withUnsafeMutableBufferPointer { buffer in
                unsafe data.deque.append(copying: buffer)
              }
            }
            data.contents.append(contentsOf: extras)
            if let range {
              expectEqual(range, layout.count ..< layout.count + c)
            }
            expectEqual(data.deque.capacity, layout.capacity)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  func test_prepend_copying() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ... layout.freeCapacity) { c in
        withEvery("source", in: CopySource.allCases) { source in
          withLifetimeTracking { tracker in
            var data = tracker.rigidDeque(with: layout)
            var extras = tracker.instances(
              for: layout.count ..< layout.count + c)
            let range: Range<Int>
            switch source {
            case .array:
              range = data.deque.prepend(copying: extras)
            case .minimalCollection:
              range = data.deque.prepend(copying: MinimalCollection(extras))
            case .span:
              let rigid = RigidArray(copying: extras)
              range = data.deque.prepend(copying: rigid.span)
            case .unsafeBufferPointer:
              range = extras.withUnsafeBufferPointer { buffer in
                unsafe data.deque.prepend(copying: buffer)
              }
            case .unsafeMutableBufferPointer:
              range = extras.withUnsafeMutableBufferPointer { buffer in
                unsafe data.deque.prepend(copying: buffer)
              }
            }
            data.contents.insert(contentsOf: extras, at: 0)
            expectEqual(range, 0 ..< c)
            expectEqual(data.deque.capacity, layout.capacity)
            expectRigidDequeContents(data.deque, equalTo: data.contents)
          }
        }
      }
    }
  }

  enum MoveSource: CaseIterable {
    case unsafeMutableBufferPointer
    case outputSpan
#if UnstableContainersPreview
    case inputSpan
#endif
  }

  func test_insert_moving() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("index", in: 0 ... layout.count) { index in
        withEvery("c", in: 0 ... layout.freeCapacity) { c in
          withEvery("source", in: MoveSource.allCases) { source in
            withLifetimeTracking { tracker in
              let added = layout.count ..< layout.count + c
              var expected = Array(layout.valueRange)
              expected.insert(contentsOf: added, at: index)
              var deque = RigidDeque(layout: layout) {
                tracker.instance(for: $0)
              }
              let range: Range<Int>
              switch source {
              case .unsafeMutableBufferPointer:
                let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                  .allocate(capacity: c)
                _ = unsafe buffer.initialize(
                  fromContentsOf: tracker.instances(for: added))
                range = unsafe deque.insert(moving: buffer, at: index)
                unsafe buffer.deallocate()
              case .outputSpan:
                var items = RigidArray(
                  capacity: c + 2, copying: tracker.instances(for: added))
                range = items.edit { deque.insert(moving: &$0, at: index) }
                expectTrue(items.isEmpty)
#if UnstableContainersPreview
              case .inputSpan:
                let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                  .allocate(capacity: c + 2)
                _ = unsafe buffer.extracting(2...).initialize(
                  fromContentsOf: tracker.instances(for: added))
                var items = unsafe InputSpan(buffer: buffer, initializedCount: c)
                range = deque.insert(moving: &items, at: index)
                expectTrue(items.isEmpty)
                _ = consume items
                unsafe buffer.deallocate()
#endif
              }
              expectEqual(range, index ..< index + c)
              expectEqual(deque.capacity, layout.capacity)
              expectEqual(tracker.instances, expected.count)
              expectRigidDequeContents(
                deque, equivalentTo: expected, by: { $0.payload == $1 })
            }
          }
        }
      }
    }
  }

  func test_replaceSubrange_moving() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 0 ... layout.freeCapacity + subrange.count) { c in
          withEvery("source", in: MoveSource.allCases) { source in
            withLifetimeTracking { tracker in
              let added = layout.count ..< layout.count + c
              var expected = Array(layout.valueRange)
              expected.replaceSubrange(subrange, with: added)
              var deque = RigidDeque(layout: layout) {
                tracker.instance(for: $0)
              }
              let range: Range<Int>
              switch source {
              case .unsafeMutableBufferPointer:
                let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                  .allocate(capacity: c)
                _ = unsafe buffer.initialize(
                  fromContentsOf: tracker.instances(for: added))
                range = unsafe deque.replaceSubrange(subrange, moving: buffer)
                unsafe buffer.deallocate()
              case .outputSpan:
                var items = RigidArray(
                  capacity: c + 2, copying: tracker.instances(for: added))
                range = items.edit {
                  deque.replaceSubrange(subrange, moving: &$0)
                }
                expectTrue(items.isEmpty)
#if UnstableContainersPreview
              case .inputSpan:
                let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                  .allocate(capacity: c + 2)
                _ = unsafe buffer.extracting(2...).initialize(
                  fromContentsOf: tracker.instances(for: added))
                var items = unsafe InputSpan(buffer: buffer, initializedCount: c)
                range = deque.replaceSubrange(subrange, moving: &items)
                expectTrue(items.isEmpty)
                _ = consume items
                unsafe buffer.deallocate()
#endif
              }
              expectEqual(range, subrange.lowerBound ..< subrange.lowerBound + c)
              expectEqual(deque.capacity, layout.capacity)
              expectEqual(tracker.instances, expected.count)
              expectRigidDequeContents(
                deque, equivalentTo: expected, by: { $0.payload == $1 })
            }
          }
        }
      }
    }
  }

  func test_append_moving() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ... layout.freeCapacity) { c in
        withEvery("source", in: MoveSource.allCases) { source in
          withLifetimeTracking { tracker in
            let added = layout.count ..< layout.count + c
            let expected = Array(layout.valueRange) + Array(added)
            var deque = RigidDeque(layout: layout) {
              tracker.instance(for: $0)
            }
            let range: Range<Int>
            switch source {
            case .unsafeMutableBufferPointer:
              let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                .allocate(capacity: c)
              _ = unsafe buffer.initialize(
                fromContentsOf: tracker.instances(for: added))
              range = unsafe deque.append(moving: buffer)
              unsafe buffer.deallocate()
            case .outputSpan:
              var items = RigidArray(
                capacity: c + 2, copying: tracker.instances(for: added))
              range = items.edit { deque.append(moving: &$0) }
              expectTrue(items.isEmpty)
#if UnstableContainersPreview
            case .inputSpan:
              let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                .allocate(capacity: c + 2)
              _ = unsafe buffer.extracting(2...).initialize(
                fromContentsOf: tracker.instances(for: added))
              var items = unsafe InputSpan(buffer: buffer, initializedCount: c)
              range = deque.append(moving: &items)
              expectTrue(items.isEmpty)
              _ = consume items
              unsafe buffer.deallocate()
#endif
            }
            expectEqual(range, layout.count ..< layout.count + c)
            expectEqual(deque.capacity, layout.capacity)
            expectEqual(tracker.instances, expected.count)
            expectRigidDequeContents(
              deque, equivalentTo: expected, by: { $0.payload == $1 })
          }
        }
      }
    }
  }

  func test_prepend_moving() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("c", in: 0 ... layout.freeCapacity) { c in
        withEvery("source", in: MoveSource.allCases) { source in
          withLifetimeTracking { tracker in
            let added = layout.count ..< layout.count + c
            let expected = Array(added) + Array(layout.valueRange)
            var deque = RigidDeque(layout: layout) {
              tracker.instance(for: $0)
            }
            let range: Range<Int>
            switch source {
            case .unsafeMutableBufferPointer:
              let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                .allocate(capacity: c)
              _ = unsafe buffer.initialize(
                fromContentsOf: tracker.instances(for: added))
              range = unsafe deque.prepend(moving: buffer)
              unsafe buffer.deallocate()
            case .outputSpan:
              var items = RigidArray(
                capacity: c + 2, copying: tracker.instances(for: added))
              range = items.edit { deque.prepend(moving: &$0) }
              expectTrue(items.isEmpty)
#if UnstableContainersPreview
            case .inputSpan:
              let buffer = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
                .allocate(capacity: c + 2)
              _ = unsafe buffer.extracting(2...).initialize(
                fromContentsOf: tracker.instances(for: added))
              var items = unsafe InputSpan(buffer: buffer, initializedCount: c)
              range = deque.prepend(moving: &items)
              expectTrue(items.isEmpty)
              _ = consume items
              unsafe buffer.deallocate()
#endif
            }
            expectEqual(range, 0 ..< c)
            expectEqual(deque.capacity, layout.capacity)
            expectEqual(tracker.instances, expected.count)
            expectRigidDequeContents(
              deque, equivalentTo: expected, by: { $0.payload == $1 })
          }
        }
      }
    }
  }

#if UnstableContainersPreview
  enum ConsumerPolicy: CaseIterable {
    case takeAll
    case takeNone
    case takeOne
  }

  func checkConsumption(
    _ layout: DequeLayout,
    removing removed: Range<Int>,
    _ operation: (
      inout RigidDeque<LifetimeTracked<Int>>,
      (inout InputSpan<LifetimeTracked<Int>>) -> Void
    ) -> Int?
  ) {
    withEvery("policy", in: ConsumerPolicy.allCases) { policy in
      withLifetimeTracking { tracker in
        var deque = RigidDeque(layout: layout) { tracker.instance(for: $0) }
        var consumed: [Int] = []
        let index = operation(&deque) { span in
          switch policy {
          case .takeAll:
            while let item = span.popFirst() { consumed.append(item.payload) }
          case .takeNone:
            break
          case .takeOne:
            if let item = span.popFirst() { consumed.append(item.payload) }
          }
        }
        if let index {
          expectEqual(index, removed.lowerBound)
        }
        var expected = Array(layout.valueRange)
        expected.removeSubrange(removed)
        expectEqual(deque.capacity, layout.capacity)
        expectEqual(tracker.instances, expected.count)
        expectRigidDequeContents(
          deque, equivalentTo: expected, by: { $0.payload == $1 })
        switch policy {
        case .takeAll:
          expectEqual(consumed, Array(removed))
        case .takeNone:
          expectEqual(consumed, [])
        case .takeOne:
          expectEqual(consumed.first, removed.first)
          expectTrue(consumed.allSatisfy { removed.contains($0) })
          expectEqual(consumed, consumed.sorted())
        }
      }
    }
  }

  func test_consumeSubrange_consumingWith() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        checkConsumption(layout, removing: subrange) { deque, consumer in
          deque.consumeSubrange(subrange, consumingWith: consumer)
        }
      }
    }
  }

  func test_consumeSubrange_RangeExpression() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("bound", in: 0 ... layout.count) { bound in
        checkConsumption(layout, removing: bound ..< layout.count) {
          deque, consumer in
          deque.consumeSubrange(bound..., consumingWith: consumer)
        }
        checkConsumption(layout, removing: 0 ..< bound) { deque, consumer in
          deque.consumeSubrange(..<bound, consumingWith: consumer)
        }
      }
    }
  }

  func test_consumeAll() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      checkConsumption(layout, removing: 0 ..< layout.count) {
        deque, consumer in
        deque.consumeAll(consumingWith: consumer)
        return nil
      }
    }
  }

  func test_consumeFirst() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("n", in: 0 ... layout.count) { n in
        checkConsumption(layout, removing: 0 ..< n) { deque, consumer in
          deque.consumeFirst(n, consumingWith: consumer)
          return nil
        }
      }
    }
  }

  func test_consumeLast() {
    withEveryDeque("layout", ofCapacities: [0, 1, 2, 3, 5, 10]) { layout in
      withEvery("n", in: 0 ... layout.count) { n in
        checkConsumption(
          layout, removing: layout.count - n ..< layout.count
        ) { deque, consumer in
          deque.consumeLast(n, consumingWith: consumer)
          return nil
        }
      }
    }
  }
#endif
}
