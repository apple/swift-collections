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
import BasicContainers
#endif
import ContainersPreview

/// Check if `left` and `right` contain equal elements in the same order.
@available(SwiftStdlib 5.0, *)
internal func expectRigidArrayContents<
  Element: Equatable,
  C2: Collection<Element>,
>(
  _ left: borrowing RigidArray<Element>,
  equalTo right: C2,
  _ message: @autoclosure () -> String = "",
  trapping: Bool = false,
  file: StaticString = #filePath,
  line: UInt = #line
) {
  expectIterableContents(
    left.span,
    equalTo: right,
    message(), trapping: trapping, file: file, line: line)
}

/// Check if `left` and `right` contain equal elements in the same order.
@available(SwiftStdlib 5.0, *)
internal func expectRigidArrayContents<
  E1: ~Copyable,
  C2: Collection,
>(
  _ left: borrowing RigidArray<E1>,
  equivalentTo right: C2,
  by areEquivalent: (borrowing E1, C2.Element) -> Bool,
  printer: (borrowing E1) -> String,
  _ message: @autoclosure () -> String = "",
  trapping: Bool = false,
  file: StaticString = #filePath,
  line: UInt = #line
) {
  expectIterableContents(
    left.span,
    equivalentTo: right,
    by: areEquivalent,
    printer: printer,
    message(), trapping: trapping, file: file, line: line)
}

@available(SwiftStdlib 5.0, *)
class RigidArrayTests: CollectionTestCase {
  func test_memory_layout() {
    let word = MemoryLayout<Int>.size
    expectEqual(MemoryLayout<RigidArray<Int>>.stride, 3 * word)
    expectEqual(MemoryLayout<RigidArray<Int>?>.stride, 3 * word)
  }

  func test_validate_Container() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let items = tracker.rigidArray(layout: layout)
        let expected = (0 ..< layout.count).map { tracker.instance(for: $0) }
        expectEqual(tracker.instances, 2 * layout.count)
        expectRigidArrayContents(items, equalTo: expected)
#if compiler(>=6.4) && UnstableContainersPreview
        if #available(SwiftStdlib 6.4, *) {
          checkContainer(items, expectedContents: expected)
        }
#endif
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_validate_DrainableContainer() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 1, 3, 6]) { layout in
      checkDrainableContainer(count: layout.count) { contents in
        RigidArray(layout: layout) { contents[$0] }
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_validate_MutableContainer() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var items = tracker.rigidArray(layout: layout)
        let expected = (0 ..< layout.count).map { tracker.instance(for: $0) }
        checkMutableContainer(&items, expectedContents: expected)
      }
    }
  }

  @available(SwiftStdlib 6.4, *)
  func test_validate_PermutableContainer() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10]) { layout in
      withLifetimeTracking { tracker in
        var items = tracker.rigidArray(layout: layout)
        let expected = (0 ..< layout.count).map { tracker.instance(for: $0) }
        checkPermutableContainer(&items, expectedContents: expected)
        var span = items.mutableSpan
        checkPermutableContainer(&span, expectedContents: expected)
        tracker.withInputSpan(layout: layout, using: { $0 }) { span in
          checkPermutableContainer(&span, expectedContents: expected)
        }
        tracker.withOutputSpan(layout: layout, using: { $0 }) { span in
          checkPermutableContainer(&span, expectedContents: expected)
        }
      }
    }
  }
#endif

  func test_empty() {
    let a = RigidArray<Int>()
    expectEqual(a.capacity, 0)
    expectEqual(a.count, 0)
    expectEqual(a.freeCapacity, 0)
    expectTrue(a.isEmpty)
    expectTrue(a.isFull)
  }

  func test_init_capacity() {
    do {
      let a = RigidArray<Int>(capacity: 0)
      expectEqual(a.capacity, 0)
      expectEqual(a.count, 0)
      expectEqual(a.freeCapacity, 0)
      expectTrue(a.isEmpty)
      expectTrue(a.isFull)
    }

    do {
      let a = RigidArray<Int>(capacity: 10)
      expectEqual(a.capacity, 10)
      expectEqual(a.count, 0)
      expectEqual(a.freeCapacity, 10)
      expectTrue(a.isEmpty)
      expectFalse(a.isFull)
    }
  }

  func test_init_generator() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        expectEqual(a.capacity, layout.capacity)
        expectEqual(a.count, layout.count)
        expectEqual(a.freeCapacity, layout.capacity - layout.count)
        expectEqual(a.isEmpty, layout.count == 0)
        expectEqual(a.isFull, layout.count == layout.capacity)
        expectRigidArrayContents(
          a,
          equivalentTo: 0 ..< layout.count,
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
      }
    }
  }

  func test_init_repeating() {
    withEvery("c", in: [0, 10, 100]) { c in
      withLifetimeTracking { tracker in
        let value = tracker.instance(for: 0)
        let a = RigidArray(repeating: value, count: c)
        expectEqual(a.capacity, c)
        expectEqual(a.count, c)
        expectEqual(a.freeCapacity, 0)
        expectEqual(a.isEmpty, c == 0)
        expectTrue(a.isFull)
        for i in 0 ..< c {
          expectIdentical(a[i], value)
        }
      }
    }
  }

  func test_init_copying_Collection() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = RigidArray(
          capacity: layout.capacity,
          copying: (0 ..< layout.count).map { tracker.instance(for: $0) })
        expectEqual(tracker.instances, layout.count)
        expectEqual(a.capacity, layout.capacity)
        expectEqual(a.count, layout.count)
        expectEqual(a.freeCapacity, layout.capacity - layout.count)
        expectEqual(a.isEmpty, layout.count == 0)
        expectEqual(a.isFull, layout.count == layout.capacity)
        for i in 0 ..< layout.count {
          expectEqual(a[i].payload, i)
        }
      }
    }
  }

#if UnstableContainersPreview
#if false // FIXME: Update
  func test_init_copying_Container() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("spanCounts", in: [
        [1],
        [3, 5, 7],
        [10, 3],
      ] as [[Int]]) { spanCounts in
        withLifetimeTracking { tracker in
          let additions = StaccatoContainer(
            contents: RigidArray(
              copying: (0 ..< layout.count).map { tracker.instance(for: $0) }),
            spanCounts: spanCounts)

          let array = RigidArray(capacity: layout.capacity, copying: additions)
          expectEqual(tracker.instances, layout.count)
          expectEqual(array.capacity, layout.capacity)
          expectEqual(array.count, layout.count)
          for i in 0 ..< layout.count {
            expectEqual(array[i].payload, i)
          }
        }
      }
    }
  }
#endif
#endif

  func test_init_copying_Span() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let b = RigidArray(capacity: layout.capacity, copying: a.span)
        expectEqual(tracker.instances, layout.count)
        expectEqual(b.capacity, layout.capacity)
        expectEqual(b.count, layout.count)
        expectEqual(b.freeCapacity, layout.capacity - layout.count)
        expectEqual(b.isEmpty, layout.count == 0)
        expectEqual(b.isFull, layout.count == layout.capacity)
        for i in 0 ..< layout.count {
          expectEqual(b[i].payload, i)
        }
        expectRigidArrayContents(
          b,
          equivalentTo: 0 ..< layout.count,
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
      }
    }
  }

  func test_span() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let span = a.span
        expectEqual(span.count, layout.count)
        for i in 0 ..< span.count {
          expectEqual(span[i].payload, i)
        }
      }
    }
  }

  func test_mutableSpan() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        var span = a.mutableSpan
        expectEqual(span.count, layout.count)
        for i in 0 ..< layout.count {
          expectEqual(span[i].payload, i)
          span[i] = tracker.instance(for: -i)
        }
        for i in 0 ..< layout.count {
          expectEqual(span[i].payload, -i)
        }
        for i in 0 ..< layout.count {
          expectEqual(a[i].payload, -i)
        }
      }
    }
  }

  func test_nextSpan_after() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let whole = a.span
        withEvery("i", in: 0 ... layout.count) { i in
          var j = i
          let span = a.nextSpan(after: &j)
          expectEqual(j, layout.count)
          expectTrue(span.isIdentical(to: whole.extracting(i...)))

          let second = a.nextSpan(after: &j)
          expectEqual(j, layout.count)
          expectTrue(second.isEmpty)
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_nextSpan_after_maxCount() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        withEvery("i", in: 0 ... layout.count) { i in
          withEvery(
            "maxCount",
            in: ([1, 2, layout.count / 2, layout.count, Int.max] as Set).filter { $0 > 0 }
          ) { maxCount in
            // Note: `a` is created here rather than captured from an outer
            // scope to work around rdar://194646603.
            let a = tracker.rigidArray(layout: layout)
            let whole = a.span
            let expected = i + Swift.min(maxCount, layout.count - i)

            var j = i
            let span = a.nextSpan(after: &j, maxCount: maxCount)
            expectEqual(j, expected)
            expectTrue(span.isIdentical(to: whole.extracting(i ..< expected)))
          }
        }
      }
    }
  }
#endif

  func test_nextSpan_after_maxCount_limitedBy() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let whole = a.span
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

              var j = i
              let span = a.nextSpan(after: &j, maxCount: maxCount, limitedBy: limit)
              expectEqual(j, expected)
              expectTrue(span.isIdentical(to: whole.extracting(i ..< expected)))
            }
          }
        }
      }
    }
  }

  func test_previousSpan_before() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let whole = a.span
        withEvery("i", in: 0 ... layout.count) { i in
          var j = i
          let first = a.previousSpan(before: &j)
          expectEqual(j, 0)
          expectTrue(first.isIdentical(to: whole.extracting(0 ..< i)))
          let second = a.previousSpan(before: &j)
          expectEqual(j, 0)
          expectTrue(second.isEmpty)
        }
      }
    }
  }

  func test_previousSpan_before_maxCount() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let whole = a.span
        withEvery("i", in: 0 ... layout.count) { i in
          withEvery(
            "maxCount",
            in: ([1, 2, layout.count / 2, layout.count, Int.max] as Set).filter { $0 > 0 }
          ) { maxCount in
            let expected = Swift.max(0, i - maxCount)

            var j = i
            let span = a.previousSpan(before: &j, maxCount: maxCount)
            expectEqual(j, expected)
            expectTrue(span.isIdentical(to: whole.extracting(expected ..< i)))
          }
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_previousSpan_before_maxCount_limitedBy() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let whole = a.span
        withEvery("i", in: 0 ... layout.count) { i in
          withEvery(
            "maxCount",
            in: ([1, 2, layout.count / 2, layout.count, Int.max] as Set).filter { $0 > 0 }
          ) { maxCount in
            withEvery("limit", in: 0 ... layout.count) { limit in
              var expected = Swift.max(0, i - maxCount)
              if limit <= i {
                expected = Swift.max(limit, expected)
              }

              // Note: `a` is passed through a `borrowing` parameter here to
              // work around rdar://194646603.
              func check(_ a: borrowing RigidArray<LifetimeTracked<Int>>) {
                var j = i
                let span = a.previousSpan(before: &j, maxCount: maxCount, limitedBy: limit)
                expectEqual(j, expected)
                if expected == i {
                  expectTrue(span.isEmpty)
                } else {
                  expectTrue(span.isIdentical(to: whole.extracting(expected ..< i)))
                }
              }
              check(a)
            }
          }
        }
      }
    }
  }
#endif

  func test_nextMutableSpan() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        var i = 0
        var span = a.nextMutableSpan(after: &i)
        expectEqual(i, layout.count)
        expectEqual(span.count, layout.count)
        span = a.nextMutableSpan(after: &i)
        expectEqual(i, layout.count)
        expectTrue(span.isEmpty)
      }
    }
  }

  func test_index_properties() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      let a = RigidArray(layout: layout, using: { $0 })
      expectEqual(a.startIndex, 0)
      expectEqual(a.endIndex, layout.count)
      expectEqual(a.indices, 0 ..< layout.count)
    }
  }

  func test_swapAt() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        withEvery("i", in: 0 ..< layout.count / 2) { i in
          a.swapAt(i, layout.count - 1 - i)
        }
        let expected = (0 ..< layout.count).reversed()
        expectRigidArrayContents(
          a,
          equivalentTo: expected,
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
        expectEqual(tracker.instances, layout.count)
      }
    }
  }

  func test_subscript_borrow() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        for i in 0 ..< layout.count {
          expectEqual(a[i].payload, i)
        }
      }
    }
  }

#if false // TODO
  func test_borrowElement() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        for i in 0 ..< layout.count {
          let item = a.borrowElement(at: i)
          expectEqual(item[].payload, i)
        }
      }
    }
  }
#endif

  func test_mutateElement() {
    func modify(tracker: LifetimeTracker, i: Int, item: inout LifetimeTracked<Int>) {
      expectEqual(item.payload, i)
      item = tracker.instance(for: -i)
    }

    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        for i in 0 ..< layout.count {
          modify(tracker: tracker, i: i, item: &a[i])
          expectEqual(tracker.instances, layout.count)
        }
      }
    }
  }

#if false // TODO
  func test_mutateElement2() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        for i in 0 ..< layout.count {
          var item = a.mutateElement(at: i)
          expectEqual(item[].payload, i)
          item[] = tracker.instance(for: -i)
          expectEqual(tracker.instances, layout.count)
        }
      }
    }
  }
#endif

  func test_equatable() {
    withSomeArrayLayouts("layoutA", ofCapacities: [0, 10, 100]) { layoutA in
      withSomeArrayLayouts("layoutB", ofCapacities: [0, 10, 100]) { layoutB in
        withLifetimeTracking { tracker in
          let a = tracker.rigidArray(layout: layoutA)
          let b = tracker.rigidArray(layout: layoutB)
          expectTrue(a.isTriviallyIdentical(to: a))
          expectEqual(
            a.isTriviallyIdentical(to: b),
            a.capacity == 0 && b.capacity == 0)
          expectEqual(a == b, layoutA.count == layoutB.count)
        }
      }
    }
  }

  func test_hashable() {
    withSomeArrayLayouts("layoutA", ofCapacities: [0, 10, 100]) { layoutA in
      withSomeArrayLayouts("layoutB", ofCapacities: [0, 10, 100]) { layoutB in
        withLifetimeTracking { tracker in
          let a = tracker.rigidArray(layout: layoutA)
          let b = tracker.rigidArray(layout: layoutB)
          // FIXME: Use checkHashable when possible
          var goodHash = false
          for i in 0 ..< 10 {
            var ha = Hasher()
            ha.combine(i)
            a.hash(into: &ha)
            let hashValueA = ha.finalize()

            var hb = Hasher()
            hb.combine(i)
            b.hash(into: &hb)
            let hashValueB = hb.finalize()

            if layoutA.count == layoutB.count {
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

  func test_descriptions() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        expectEqual(a.description, "<\(layout.count) items>")
        expectEqual(a.debugDescription, "<\(layout.count) items>")
      }
    }
  }

  func test_edit() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        a.edit { span in
          expectEqual(span.capacity, layout.capacity)
          expectEqual(span.count, layout.count)
          if span.count > 0 { // FIXME: rdar://158440246
            span.removeAll()
          }
          expectEqual(tracker.instances, 0)
        }
        expectEqual(a.count, 0)

        a.edit { span in
          expectEqual(span.capacity, layout.capacity)
          expectEqual(span.count, 0)
          for i in 0 ..< span.capacity {
            span.append(tracker.instance(for: -i))
          }
          expectEqual(tracker.instances, layout.capacity)
        }
        expectEqual(a.count, layout.capacity)

        struct TestError: Error {}

        expectThrows {
          try a.edit { span in
            expectEqual(tracker.instances, layout.capacity)
            while !span.isEmpty {
              if span.count == layout.count { break }
              let old = span.removeLast()
              expectEqual(old.payload, -span.count)
            }
            throw TestError()
          }
        }
        errorHandler: { error in
          expectTrue(error is TestError)
        }
        expectRigidArrayContents(
          a,
          equivalentTo: (0 ..< layout.count).map { -$0 },
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
        expectEqual(tracker.instances, layout.count)
      }
    }
  }

  @available(*, deprecated)
  func test_reallocate() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery(
        "newCapacity",
        in: [
          layout.capacity, layout.count, layout.count + 1, layout.capacity + 1
        ] as Set<Int>
      ) { newCapacity in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)
          expectEqual(a.count, layout.count)
          expectEqual(a.capacity, layout.capacity)
          a.reallocate(capacity: newCapacity)
          expectEqual(a.count, layout.count)
          expectEqual(a.capacity, newCapacity)
          expectEqual(tracker.instances, layout.count)
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_setCapacity() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery(
        "newCapacity",
        in: [
          layout.capacity, layout.count, layout.count + 1, layout.capacity + 1,
          0, layout.count - 1
        ] as Set<Int>
      ) { newCapacity in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)
          expectEqual(a.count, layout.count)
          expectEqual(a.capacity, layout.capacity)
          a.setCapacity(newCapacity)
          expectEqual(a.count, layout.count)
          expectEqual(a.capacity, Swift.max(newCapacity, layout.count))
          expectEqual(tracker.instances, layout.count)
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_setCapacity_toZero_doesNotLeak() {
    expectNoHeapGrowth(tolerance: 64 * 1024) {
      for _ in 0 ..< 10_000 {
        var array = RigidArray<Int>(capacity: 10)
        array.setCapacity(0)
        expectEqual(array.capacity, 0)
        array.setCapacity(5)
        array.append(1)
        array.removeAll()
        array.setCapacity(0)
        expectEqual(array.capacity, 0)
        _ = consume array
      }
    }
  }

  func test_reserveCapacity() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery(
        "newCapacity",
        in: [
          0, layout.count - 1, layout.count, layout.count + 1,
          layout.capacity, layout.capacity + 1
        ] as Set
      ) { newCapacity in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)
          expectEqual(a.count, layout.count)
          expectEqual(a.capacity, layout.capacity)
          a.reserveCapacity(newCapacity)
          expectEqual(a.count, layout.count)
          expectEqual(a.capacity, Swift.max(layout.capacity, newCapacity))
          expectEqual(tracker.instances, layout.count)
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_copy() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        let a = tracker.rigidArray(layout: layout)
        let b = a.clone()
        expectEqual(b.count, layout.count)
        expectEqual(b.capacity, layout.count)
        expectEqual(tracker.instances, layout.count)
        expectRigidArrayContents(
          a,
          equivalentTo: 0 ..< layout.count,
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
        expectRigidArrayContents(
          b,
          equivalentTo: 0 ..< layout.count,
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
      }
    }
  }

  func test_copy_capacity() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery(
        "newCapacity",
        in: [layout.count, layout.count + 1, layout.capacity, layout.capacity + 1] as Set
      ) { newCapacity in
        withLifetimeTracking { tracker in
          let a = tracker.rigidArray(layout: layout)
          let b = a.clone(capacity: newCapacity)
          expectEqual(b.count, layout.count)
          expectEqual(b.capacity, newCapacity)
          expectEqual(tracker.instances, layout.count)
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
          expectRigidArrayContents(
            b,
            equivalentTo: 0 ..< layout.count,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_removeAll() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        a.removeAll()
        expectTrue(a.isEmpty)
        expectEqual(a.capacity, layout.capacity)
        expectEqual(tracker.instances, 0)
      }
    }
  }

  func test_removeLast() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        withEvery("i", in: 0 ..< layout.count) { i in
          let old = a.removeLast()
          expectEqual(old.payload, layout.count - 1 - i)
          expectEqual(a.count, layout.count - 1 - i)
          expectEqual(a.capacity, layout.capacity)
        }
        expectEqual(tracker.instances, 0)
      }
    }
  }

  func test_removeLast_k() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("k", in: 0 ..< layout.count) { k in
        withLifetimeTracking { tracker in
          var expected = Array(0 ..< layout.count)
          expected.removeLast(k)

          var a = tracker.rigidArray(layout: layout)
          expectEqual(tracker.instances, layout.count)
          a.removeLast(k)
          expectEqual(tracker.instances, layout.count - k)
          expectRigidArrayContents(
            a,
            equivalentTo: expected,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_remove_at() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("i", in: 0 ..< layout.count) { i in
        withLifetimeTracking { tracker in
          var expected = Array(0 ..< layout.count)
          expected.remove(at: i)

          var a = tracker.rigidArray(layout: layout)
          let old = a.remove(at: i)
          expectEqual(old.payload, i)
          expectRigidArrayContents(
            a,
            equivalentTo: expected,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_removeSubrange() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEveryRange("range", in: 0 ..< layout.count) { range in
        withLifetimeTracking { tracker in
          var expected = Array(0 ..< layout.count)
          expected.removeSubrange(range)

          var a = tracker.rigidArray(layout: layout)
          a.removeSubrange(range)
          expectRigidArrayContents(
            a,
            equivalentTo: expected,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

#if false // TODO
  func test_removeAll_where() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var expected = Array(0 ..< layout.count)
        expected.removeAll(where: { $0.isMultiple(of: 2) })

        var a = tracker.rigidArray(layout: layout)
        a.removeAll(where: { $0.payload.isMultiple(of: 2) })
        expectRigidArrayContents(
          a, equivalentTo: expected, by: { $0.payload == $1 })
      }
    }
  }
#endif

  func test_popLast() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var expected = Array(0 ..< layout.count)
        let expectedItem = expected.popLast()

        var a = tracker.rigidArray(layout: layout)
        let item = a.popLast()

        expectEquivalent(item, expectedItem, by: { $0?.payload == $1 })
        expectRigidArrayContents(
          a,
          equivalentTo: expected,
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
      }
    }
  }

  func test_append() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        for i in layout.count ..< layout.capacity {
          a.append(tracker.instance(for: i))
          expectEqual(a.count, i + 1)
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< i + 1,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
        expectTrue(a.isFull)
        expectEqual(tracker.instances, layout.capacity)
      }
    }
  }

  func test_pushLast() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        for i in layout.count ..< layout.capacity {
          expectNil(a.pushLast(tracker.instance(for: i)))
          expectEqual(a.count, i + 1)
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< i + 1,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
        expectTrue(a.isFull)
        let final = a.pushLast(tracker.instance(for: layout.capacity))
        expectNotNil(final) { value in
          expectEqual(value.payload, layout.capacity)
        }
      }
    }
  }

  func test_append_addingCount_full() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)
          a.append(addingCount: c) { target in
            expectEqual(target.freeCapacity, c)
            for i in 0 ..< c {
              target.append(tracker.instance(for: layout.count + i))
            }
          }
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count + c,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_append_addingCount_partial() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      guard layout.freeCapacity > 0 else { return }
      withEvery("c", in: 1 ..< layout.freeCapacity) { c in
        withEvery("n", in: [0, 1, c / 2, c - 1] as Set) { n in
          withLifetimeTracking { tracker in
            var a = tracker.rigidArray(layout: layout)
            a.append(addingCount: c) { target in
              expectEqual(target.freeCapacity, c)
              for i in layout.count ..< layout.count + n {
                target.append(tracker.instance(for: i))
              }
            }
            expectRigidArrayContents(
              a,
              equivalentTo: 0 ..< layout.count + n,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
          }
        }
      }
    }
  }

  func test_append_moving_UnsafeMutableBufferPointer() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("c", in: 0 ..< layout.freeCapacity) { c in
        withLifetimeTracking { tracker in
          let additions = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
            .allocate(capacity: c)
          for i in 0 ..< c {
            unsafe additions.initializeElement(
              at: i,
              to: tracker.instance(for: layout.count + i))
          }

          var a = tracker.rigidArray(layout: layout)
          unsafe a.append(moving: additions)

          unsafe additions.deallocate()

          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count + c,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

#if UnstableContainersPreview
  func test_append_moving_InputSpan() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 1, 5, 10]) { layout in
      withSomeArrayLayouts("spanLayout", ofCapacities: 0 ..< layout.freeCapacity) { spanLayout in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)

          tracker.withInputSpan(
            layout: spanLayout,
            using: { layout.count + $0 }
          ) { span in
            a.append(moving: &span)
          }

          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count + spanLayout.count,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }
#endif

  func test_append_moving_OutputSpan() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 1, 5, 10]) { layout in
      withSomeArrayLayouts("spanLayout", ofCapacities: 0 ..< layout.freeCapacity) { spanLayout in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)

          tracker.withOutputSpan(
            layout: spanLayout,
            using: { layout.count + $0 }
          ) { span in
            a.append(moving: &span)
          }

          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.count + spanLayout.count,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
        }
      }
    }
  }

  func test_append_copying_MinimalSequence() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("isContiguous", in: [false, true]) { isContiguous in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)
          a.append(copying: MinimalSequence(
            elements: (layout.count ..< layout.capacity).map { tracker.instance(for: $0) },
            underestimatedCount: .half,
            isContiguous: isContiguous))
          expectTrue(a.isFull)
          expectEqual(tracker.instances, layout.capacity)
        }
      }
    }
  }

  func test_append_copying_Span() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withLifetimeTracking { tracker in
        var a = tracker.rigidArray(layout: layout)
        let b = tracker.rigidArray(
          layout: ArrayLayout(
            capacity: layout.capacity - layout.count,
            count: layout.capacity - layout.count),
          using: { layout.count + $0 })
        a.append(copying: b.span)
        expectTrue(a.isFull)
        expectRigidArrayContents(
          a,
          equivalentTo: 0 ..< layout.capacity,
          by: { $0.payload == $1 },
          printer: { "\($0.payload)" })
        expectEqual(tracker.instances, layout.capacity)
      }
    }
  }

#if UnstableContainersPreview
#if false // FIXME: Update
  func test_append_copying_Container() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("spanCount", in: 1 ... Swift.max(1, layout.capacity - layout.count)) { spanCount in
        withLifetimeTracking { tracker in
          var a = tracker.rigidArray(layout: layout)

          let addition = (layout.count ..< layout.capacity).map { tracker.instance(for: $0) }
          let b = StaccatoContainer(
            contents: RigidArray(copying: addition),
            spanCounts: [spanCount])
          a.append(copying: b)
          expectTrue(a.isFull)
          expectRigidArrayContents(
            a,
            equivalentTo: 0 ..< layout.capacity,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
          expectEqual(tracker.instances, layout.capacity)
        }
      }
    }
  }
#endif
#endif

#if compiler(>=6.4)
  func test_append_copying_throwingIterable_keepsCopiedItems() {
    guard #available(SwiftStdlib 6.4, *) else { return }
    // https://github.com/apple/swift-collections/issues/866
    withEvery("capacity", in: [3, 5]) { capacity in
      withEvery("throwAfter", in: 0 ... 3) { throwAfter in
        withLifetimeTracking { tracker in
          var a = RigidArray<LifetimeTracked<Int>>(capacity: capacity)
          let source = _ThrowingIterable(
            items: (0 ..< throwAfter).map { tracker.instance(for: $0) })
          do {
            try a.append(copying: source)
            expectFailure("append(copying:) should have thrown")
          } catch {}
          expectEqual(a.count, throwAfter)
          expectEqual(
            (0 ..< a.count).map { a[$0].payload }, Array(0 ..< throwAfter))
        }
      }
    }
  }

  func test_init_capacity_copying_throwingIterable_doesNotLeak() {
    guard #available(SwiftStdlib 6.4, *) else { return }
    // https://github.com/apple/swift-collections/issues/866
    withEvery("throwAfter", in: 0 ... 3) { throwAfter in
      withLifetimeTracking { tracker in
        let source = _ThrowingIterable(
          items: (0 ..< throwAfter).map { tracker.instance(for: $0) })
        do {
          _ = try RigidArray(capacity: 5, copying: source)
          expectFailure("init(capacity:copying:) should have thrown")
        } catch {}
      }
    }
  }

  func test_append_copying_throwingIterableSequence_afterExistingItems() {
    guard #available(SwiftStdlib 6.4, *) else { return }
    // https://github.com/apple/swift-collections/issues/866
    func append<S: Iterable & Sequence>(
      _ source: S, to array: inout RigidArray<S.Element>
    ) throws(S.Failure) {
      try array.append(copying: source)
    }

    withEvery("throwAfter", in: 0 ... 4) { throwAfter in
      withEvery("spanSize", in: [1, 2, 3]) { spanSize in
        withEvery("spare", in: [0, 2]) { spare in
          withLifetimeTracking { tracker in
            // Two existing items, then exactly enough room (so the fit check
            // throws) or two slots more.
            var a = RigidArray<LifetimeTracked<Int>>(
              capacity: 2 + throwAfter + spare)
            a.append(tracker.instance(for: -2))
            a.append(tracker.instance(for: -1))
            let source = _ThrowingIterableSequence(
              base: _ThrowingIterable(
                items: (0 ..< throwAfter).map { tracker.instance(for: $0) },
                spanSize: spanSize))
            do {
              try append(source, to: &a)
              expectFailure("append(copying:) should have thrown")
            } catch {}
            expectEqual(
              (0 ..< a.count).map { a[$0].payload },
              [-2, -1] + Array(0 ..< throwAfter))
          }
        }
      }
    }
  }

  func test_init_capacity_copying_throwingIterableSequence_doesNotLeak() {
    guard #available(SwiftStdlib 6.4, *) else { return }
    // https://github.com/apple/swift-collections/issues/866
    withEvery("throwAfter", in: 0 ... 4) { throwAfter in
      withEvery("spanSize", in: [1, 2, 3]) { spanSize in
        withEvery("spare", in: [0, 2]) { spare in
          withLifetimeTracking { tracker in
            let source = _ThrowingIterableSequence(
              base: _ThrowingIterable(
                items: (0 ..< throwAfter).map { tracker.instance(for: $0) },
                spanSize: spanSize))
            do {
              _ = try RigidArray(capacity: throwAfter + spare, copying: source)
              expectFailure("init(capacity:copying:) should have thrown")
            } catch {}
          }
        }
      }
    }
  }
#endif

  func test_insert_at() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      guard layout.count < layout.capacity else { return }
      withEvery("i", in: 0 ... layout.count) { i in
        withLifetimeTracking { tracker in
          var expected = Array(0 ..< layout.count)
          expected.insert(-1, at: i)

          var a = tracker.rigidArray(layout: layout)
          a.insert(tracker.instance(for: -1), at: i)

          expectRigidArrayContents(
            a,
            equivalentTo: expected,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
          expectEqual(tracker.instances, layout.count + 1)
        }
      }
    }
  }

  func test_insert_addingCount_full() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 20]) { layout in
      withEvery("i", in: 0 ..< layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            var a = tracker.rigidArray(layout: layout)

            a.insert(addingCount: c, at: i) { target in
              expectEqual(target.freeCapacity, c)
              for i in 0 ..< c {
                target.append(tracker.instance(for: layout.count + i))
              }
            }

            var expected = Array(0 ..< layout.count)
            expected.insert(
              contentsOf: layout.count ..< layout.count + c,
              at: i)

            expectRigidArrayContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
          }
        }
      }
    }
  }

  func test_insert_addingCount_partial() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      guard !layout.isFull else { return }
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 1 ..< layout.freeCapacity) { c in
          withEvery("n", in: [0, 1, c / 2, c - 1] as Set) { n in
            withLifetimeTracking { tracker in
              var a = tracker.rigidArray(layout: layout)

              a.insert(addingCount: c, at: i) { target in
                expectTrue(target.isEmpty)
                expectEqual(target.freeCapacity, c)
                for i in 0 ..< n {
                  target.append(tracker.instance(for: layout.count + i))
                }
              }
              expectEqual(a.count, layout.count + n)

              var expected = Array(0 ..< layout.count)
              expected.insert(
                contentsOf: layout.count ..< layout.count + n,
                at: i)

              expectRigidArrayContents(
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

  func test_insert_moving_UnsafeMutableBufferPointer() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("c", in: 0 ..< layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            let additions = UnsafeMutableBufferPointer<LifetimeTracked<Int>>
              .allocate(capacity: c)
            for i in 0 ..< c {
              unsafe additions.initializeElement(
                at: i,
                to: tracker.instance(for: layout.count + i))
            }

            var a = tracker.rigidArray(layout: layout)
            unsafe a.insert(moving: additions, at: i)

            unsafe additions.deallocate()

            var expected = Array(0 ..< layout.count)
            expected.insert(contentsOf: layout.count ..< layout.count + c, at: i)

            expectRigidArrayContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
          }
        }
      }
    }
  }

#if UnstableContainersPreview
  func test_insert_moving_InputSpan() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 1, 5, 10]) { layout in
      withSomeArrayLayouts("spanLayout", ofCapacities: 0 ..< layout.freeCapacity) { spanLayout in
        withEvery("i", in: 0 ... layout.count) { i in
          withLifetimeTracking { tracker in
            var a = tracker.rigidArray(layout: layout)

            tracker.withInputSpan(
              layout: spanLayout,
              using: { layout.count + $0 }
            ) { span in
              a.insert(moving: &span, at: i)
            }

            var expected = Array(0 ..< layout.count)
            expected.insert(
              contentsOf: layout.count ..< layout.count + spanLayout.count,
              at: i)

            expectRigidArrayContents(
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

  func test_insert_moving_OutputSpan() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 1, 5, 10]) { layout in
      withSomeArrayLayouts("spanLayout", ofCapacities: 0 ..< layout.freeCapacity) { spanLayout in
        withEvery("i", in: 0 ... layout.count) { i in
          withLifetimeTracking { tracker in
            var a = tracker.rigidArray(layout: layout)

            tracker.withOutputSpan(
              layout: spanLayout,
              using: { layout.count + $0 }
            ) { span in
              a.insert(moving: &span, at: i)
            }

            var expected = Array(0 ..< layout.count)
            expected.insert(
              contentsOf: layout.count ..< layout.count + spanLayout.count,
              at: i)

            expectRigidArrayContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
          }
        }
      }
    }
  }

  func test_insert_copying_Collection() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("isContiguous", in: [false, true]) { isContiguous in
          withLifetimeTracking { tracker in
            let addition = (layout.count ..< layout.capacity)

            var expected = Array(0 ..< layout.count)
            expected.insert(contentsOf: addition, at: i)

            let trackedAddition = MinimalCollection(
              addition.map { tracker.instance(for: $0) },
              isContiguous: isContiguous)
            var a = tracker.rigidArray(layout: layout)
            a.insert(copying: trackedAddition, at: i)

            expectRigidArrayContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
            expectEqual(tracker.instances, layout.capacity)
          }
        }
      }
    }
  }

  func test_insert_copying_Span() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 100]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withLifetimeTracking { tracker in
          let addition = Array(layout.count ..< layout.capacity)

          var expected = Array(0 ..< layout.count)
          expected.insert(contentsOf: addition, at: i)

          var a = tracker.rigidArray(layout: layout)
          let rigidAddition = RigidArray(capacity: addition.count) { span in
            for i in 0 ..< addition.count {
              span.append(tracker.instance(for: addition[i]))
            }
          }
          a.insert(copying: rigidAddition.span, at: i)

          expectRigidArrayContents(
            a,
            equivalentTo: expected,
            by: { $0.payload == $1 },
            printer: { "\($0.payload)" })
          expectEqual(tracker.instances, layout.capacity)
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_insert_copying_Container() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      withEvery("i", in: 0 ... layout.count) { i in
        withEvery("spanCount", in: 1 ... Swift.max(1, layout.capacity - layout.count)) { spanCount in
          withLifetimeTracking { tracker in

            var expected = Array(0 ..< layout.count)
            let addition = Array(layout.count ..< layout.capacity)
            expected.insert(contentsOf: addition, at: i)

            var a = tracker.rigidArray(layout: layout)
            let rigidAddition = StaccatoContainer(
              count: addition.count,
              spanCounts: [spanCount]
            ) {
              tracker.instance(for: addition[$0])
            }
            a.insert(copying: rigidAddition, at: i)

            expectRigidArrayContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
            expectEqual(tracker.instances, layout.capacity)
          }
        }
      }
    }
  }
#endif

  func test_replace_addingCount_full() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 10, 20]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 0 ..< subrange.count + layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            var a = tracker.rigidArray(layout: layout)

            a.replaceSubrange(subrange, addingCount: c) { target in
              expectEqual(target.freeCapacity, c)
              for i in 0 ..< c {
                target.append(tracker.instance(for: layout.count + i))
              }
            }

            var expected = Array(0 ..< layout.count)
            expected.replaceSubrange(
              subrange,
              with: layout.count ..< layout.count + c)

            expectRigidArrayContents(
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
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      guard !layout.isFull else { return }
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 1 ..< layout.freeCapacity) { c in
          withEvery("n", in: [0, 1, c / 2, c - 1] as Set) { n in
            withLifetimeTracking { tracker in
              var a = tracker.rigidArray(layout: layout)

              let r = a.replaceSubrange(subrange, addingCount: c) { target in
                expectTrue(target.isEmpty)
                expectEqual(target.freeCapacity, c)
                for i in 0 ..< n {
                  target.append(tracker.instance(for: layout.count + i))
                }
              }
              expectEqual(r, subrange.lowerBound ..< subrange.lowerBound + n)
              expectEqual(a.count, layout.count - subrange.count + n)

              var expected = Array(0 ..< layout.count)
              expected.replaceSubrange(
                subrange,
                with: layout.count ..< layout.count + n)

              expectRigidArrayContents(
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
  func test_replace_consuming_full() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 0 ..< subrange.count + layout.freeCapacity) { c in
          withLifetimeTracking { tracker in
            var a = tracker.rigidArray(layout: layout)

            a.replaceSubrange(
              subrange,
              consumingWith: { span in
                expectFalse(span.isEmpty)
                for i in 0 ..< subrange.count {
                  expectEqual(span[i].payload, subrange.lowerBound + i)
                }
                span.removeAll()
              },
              addingCount: c
            ) { target in
              expectEqual(target.freeCapacity, c)
              for i in 0 ..< c {
                target.append(tracker.instance(for: layout.count + i))
              }
            }

            var expected = Array(0 ..< layout.count)
            expected.replaceSubrange(subrange, with: layout.count ..< layout.count + c)

            expectRigidArrayContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
            expectEqual(tracker.instances, layout.count - subrange.count + c)
          }
        }
      }
    }
  }

  func test_replace_consuming_partial() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      guard !layout.isFull else { return }
      withEveryRange("subrange", in: 0 ..< layout.count) { subrange in
        withEvery("c", in: 1 ..< layout.freeCapacity) { c in
          withEvery("n", in: [0, 1, c / 2, c - 1] as Set) { n in
            withLifetimeTracking { tracker in
              var a = tracker.rigidArray(layout: layout)

              let r = a.replaceSubrange(
                subrange,
                consumingWith: { span in
                  expectFalse(span.isEmpty)
                  for i in 0 ..< subrange.count {
                    expectEqual(span[i].payload, subrange.lowerBound + i)
                  }
                  span.removeAll()
                },
                addingCount: c
              ) { target in
                expectTrue(target.isEmpty)
                expectEqual(target.freeCapacity, c)
                for i in 0 ..< n {
                  target.append(tracker.instance(for: layout.count + i))
                }
              }

              expectEqual(r, subrange.lowerBound ..< subrange.lowerBound + n)
              expectEqual(a.count, layout.count - subrange.count + n)
              expectEqual(tracker.instances, layout.count - subrange.count + n)

              var expected = Array(0 ..< layout.count)
              expected.replaceSubrange(subrange, with: layout.count ..< layout.count + n)

              expectRigidArrayContents(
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

  func test_replace_Collection() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("range", in: 0 ..< layout.count) { range in
        withEvery("isContiguous", in: [false, true]) { isContiguous in
          withEvery("c", in: 0 ..< layout.capacity - layout.count + range.count) { c in
            withLifetimeTracking { tracker in
              var expected = Array(0 ..< layout.count)
              let addition = (0 ..< c).map { -100 - $0 }
              expected.replaceSubrange(range, with: addition)

              let trackedAddition = MinimalCollection(
                addition.map { tracker.instance(for: $0) },
                isContiguous: isContiguous)
              var a = tracker.rigidArray(layout: layout)
              a.replaceSubrange(range, copying: trackedAddition)

              expectRigidArrayContents(
                a,
                equivalentTo: expected,
                by: { $0.payload == $1 },
                printer: { "\($0.payload)" })
              expectEqual(tracker.instances, layout.count - range.count + c)
            }
          }
        }
      }
    }
  }
  func test_replace_Span() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("range", in: 0 ..< layout.count) { range in
        withEvery("c", in: 0 ..< layout.capacity - layout.count + range.count) { c in
          withLifetimeTracking { tracker in
            var expected = Array(0 ..< layout.count)
            let addition = (0 ..< c).map { -100 - $0 }
            expected.replaceSubrange(range, with: addition)

            var a = tracker.rigidArray(layout: layout)
            let trackedAddition = RigidArray(copying: addition.map { tracker.instance(for: $0) })
            a.replaceSubrange(range, copying: trackedAddition.span)

            expectRigidArrayContents(
              a,
              equivalentTo: expected,
              by: { $0.payload == $1 },
              printer: { "\($0.payload)" })
            expectEqual(tracker.instances, layout.count - range.count + c)
          }
        }
      }
    }
  }

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_replace_Container() {
    withSomeArrayLayouts("layout", ofCapacities: [0, 5, 10]) { layout in
      withEveryRange("range", in: 0 ..< layout.count) { range in
        withEvery("c", in: 0 ..< layout.capacity - layout.count + range.count) { c in
          withEvery("spanCount", in: 1 ... Swift.max(1, layout.capacity - layout.count)) { spanCount in
            withLifetimeTracking { tracker in
              var expected = Array(0 ..< layout.count)
              let addition = (0 ..< c).map { -100 - $0 }
              expected.replaceSubrange(range, with: addition)

              var a = tracker.rigidArray(layout: layout)
              let trackedAddition = StaccatoContainer(
                count: addition.count,
                spanCounts: [spanCount]
              ) {
                tracker.instance(for: addition[$0])
              }
              a.replaceSubrange(range, copying: trackedAddition)

              expectRigidArrayContents(
                a,
                equivalentTo: expected,
                by: { $0.payload == $1 },
                printer: { "\($0.payload)" })
              expectEqual(tracker.instances, layout.count - range.count + c)
            }
          }
        }
      }
    }
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_borrowing_map() {
    let c = 100
    let items = RigidArray(capacity: c, copying: 0 ..< c)
    let transformed = items.makeBorrowingIterator()
      .map { 2 * $0 }
      .collect(into: UniqueArray.self)
    expectEqual(transformed.count, c)
    //expectEqual(transformed.capacity, c) // FIXME: Would be nice

    let expected = (0 ..< c).map { 2 * $0 }
    expectUniqueArrayContents(transformed, equalTo: expected)
  }

  @available(SwiftStdlib 6.4, *)
  func test_borrowing_filter() {
    let c = 100
    let items = RigidArray(capacity: c, copying: 0 ..< c)
    let transformed = items.makeBorrowingIterator()
      .filter { !$0.isMultiple(of: 6) }
      .copy()
      .collect(into: UniqueArray.self)
    expectEqual(transformed.count, 5 * c / 6)

    let expected = (0 ..< c).filter { !$0.isMultiple(of: 6) }
    expectUniqueArrayContents(transformed, equalTo: expected)
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_init_capacity_from_Producer() {
    // FIXME: Create a separate test suite for BorrowingIteratorProtocol.map, and devise a specific test for .init(capacity:from:)
    struct E: Error {}
    let c = 10
    let items = RigidArray<Int>(capacity: c, copying: 0 ..< c)
    let p = items.makeBorrowingIterator()
      .mapError(to: E.self)
      .map { (x: borrowing Int) -> Int in copy x }
    let result = try! RigidArray<Int>(capacity: c, from: p)
    expectEqual(result.count, c)
    expectRigidArrayContents(result, equalTo: 0 ..< c)
  }
#endif

#if compiler(>=6.4) && UnstableContainersPreview
  @available(SwiftStdlib 6.4, *)
  func test_consume_subrange_drainNext() {
    withLifetimeTracking { tracker in
      var a = RigidArray<LifetimeTracked<Int>>(capacity: 4)
      for i in 0 ..< 4 {
        a.append(tracker.instance(for: i))
      }

      var consumer = a.consumeSubrange(0 ..< 2)
      let span = consumer.drainNext(maxCount: .max)

      expectEqual(span.count, 2)
      expectEqual(span[0].payload, 0)
      expectEqual(span[1].payload, 1)
    }
  }
#endif
}

#if compiler(>=6.4)
/// An `Iterable` that hands out its items in spans of up to `spanSize`,
/// then throws.
@available(SwiftStdlib 6.4, *)
private struct _ThrowingIterable<Element>: Iterable {
  struct Failure: Error {}

  var items: [Element]
  var spanSize = 1

  func makeBorrowingIterator() -> Iterator {
    Iterator(items: items, spanSize: spanSize)
  }

  struct Iterator: BorrowingIteratorProtocol {
    var items: [Element]
    var spanSize: Int
    var offset = 0

    @_lifetime(&self)
    mutating func nextSpan(maxCount: Int) throws(Failure) -> Span<Element> {
      guard offset < items.count else { throw Failure() }
      let end = Swift.min(
        offset + Swift.min(spanSize, maxCount), items.count)
      defer { offset = end }
      return items.span.extracting(offset ..< end)
    }
  }
}

/// The same source, also conforming to `Sequence`, so that calls pick the
/// `Iterable & Sequence` overloads.
@available(SwiftStdlib 6.4, *)
private struct _ThrowingIterableSequence<Element>: Iterable, Sequence {
  typealias Failure = _ThrowingIterable<Element>.Failure

  var base: _ThrowingIterable<Element>

  func makeIterator() -> Array<Element>.Iterator { base.items.makeIterator() }

  func makeBorrowingIterator() -> _ThrowingIterable<Element>.Iterator {
    base.makeBorrowingIterator()
  }
}
#endif
