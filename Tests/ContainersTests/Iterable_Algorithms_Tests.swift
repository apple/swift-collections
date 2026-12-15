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
import SpanPreview
import BasicContainers
#endif
import ContainersPreview

#if compiler(>=6.4) && UnstableContainersPreview

@available(SwiftStdlib 6.4, *)
final class Iterable_Algorithms_Tests: CollectionTestCase {
  struct TestError: Error, Equatable {
    let value: Int
  }

  struct OtherError: Error, Equatable {
    let value: Int
  }

  func test_reduce() {
    withEvery("count", in: [0, 1, 2, 7, 16]) { count in
      withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
        let items = CustomIterable<Int, Never>(chunkSize: chunkSize) {
          $0 < count ? $0 : nil
        }
        let reduced = items.reduce([Int]()) { result, item in
          var result = result
          result.append(item)
          return result
        }
        expectEqual(reduced, Array(0 ..< count))
        let reducedInto = items.reduce(into: [Int]()) { $0.append($1) }
        expectEqual(reducedInto, Array(0 ..< count))
      }
    }
  }

  func test_reduce_throwingClosure() {
    withEvery("count", in: [1, 2, 7, 16]) { count in
      withEvery("failAt", in: 0 ..< count) { failAt in
        withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
          let items = CustomIterable<Int, TestError>(chunkSize: chunkSize) {
            $0 < count ? $0 : nil
          }
          var seen: [Int] = []
          do throws(TestError) {
            _ = try items.reduce(0) { result, item throws(TestError) in
              seen.append(item)
              if item == failAt { throw TestError(value: item) }
              return result + item
            }
            expectFailure("reduce did not throw")
          } catch {
            expectEqual(error, TestError(value: failAt))
          }
          expectEqual(seen, Array(0 ... failAt))

          seen = []
          do throws(TestError) {
            _ = try items.reduce(into: 0) { result, item throws(TestError) in
              seen.append(item)
              if item == failAt { throw TestError(value: item) }
              result += item
            }
            expectFailure("reduce(into:) did not throw")
          } catch {
            expectEqual(error, TestError(value: failAt))
          }
          expectEqual(seen, Array(0 ... failAt))
        }
      }
    }
  }

  func test_reduce_throwingSource() {
    withEvery("count", in: [1, 2, 7, 16]) { count in
      withEvery("failAt", in: 0 ..< count) { failAt in
        withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
          let items = CustomIterable<Int, TestError>(chunkSize: chunkSize) {
            i throws(TestError) in
            if i == failAt { throw TestError(value: i) }
            return i < count ? i : nil
          }
          var seen: [Int] = []
          do throws(TestError) {
            _ = try items.reduce(into: 0) { result, item in
              seen.append(item)
              result += item
            }
            expectFailure("reduce(into:) did not throw")
          } catch {
            expectEqual(error, TestError(value: failAt))
          }
          expectEqual(seen, Array(0 ..< failAt))
        }
      }
    }
  }

  func test_elementsEqual() {
    withEvery("count", in: [0, 1, 2, 7, 16]) { count in
      withEvery(
        "otherCount",
        in: Set([0, count - 1, count, count + 1]).filter { $0 >= 0 }.sorted()
      ) { otherCount in
        withEvery(
          "mismatch",
          in: [nil] + Array(0 ..< Swift.min(count, otherCount)) as [Int?]
        ) { mismatch in
          withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
            withEvery("otherChunkSize", in: [1, 2, 3, 16]) { otherChunkSize in
              let items = CustomIterable<Int, Never>(chunkSize: chunkSize) {
                $0 < count ? $0 : nil
              }
              let other = CustomIterable<Int, Never>(chunkSize: otherChunkSize) {
                guard $0 < otherCount else { return nil }
                return $0 == mismatch ? -1 : $0
              }
              let expected = count == otherCount && mismatch == nil
              expectEqual(items.elementsEqual(other), expected)
              expectEqual(items.elementsEqual(other, by: { $0 == $1 }), expected)
              expectEqual(
                items.makeBorrowingIterator()
                  .elementsEqual(other.makeBorrowingIterator()),
                expected)
              expectEqual(
                items.makeBorrowingIterator()
                  .elementsEqual(other.makeBorrowingIterator(), by: { $0 == $1 }),
                expected)
            }
          }
        }
      }
    }
  }

  func test_filter() {
    withEvery("count", in: [0, 1, 2, 7, 16]) { count in
      withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
        withEvery("divisor", in: [1, 2, 3, 100]) { divisor in
          let items = CustomIterable<Int, Never>(chunkSize: chunkSize) {
            $0 < count ? $0 : nil
          }
          let filtered = items.filter { $0.isMultiple(of: divisor) }
          let actual = filtered.reduce(into: [Int]()) { $0.append($1) }
          expectEqual(actual, (0 ..< count).filter { $0.isMultiple(of: divisor) })
        }
      }
    }
  }

  func test_mapError() {
    withEvery("count", in: [1, 2, 7, 16]) { count in
      withEvery("failAt", in: 0 ..< count) { failAt in
        withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
          let items = CustomIterable<Int, TestError>(chunkSize: chunkSize) {
            i throws(TestError) in
            if i == failAt { throw TestError(value: i) }
            return i < count ? i : nil
          }
          var seen: [Int] = []
          let mapped = items.makeBorrowingIterator()
            .mapError { OtherError(value: $0.value + 1000) }
          do throws(OtherError) {
            _ = try mapped.reduce(into: 0) { result, item in
              seen.append(item)
              result += item
            }
            expectFailure("reduce(into:) did not throw")
          } catch {
            expectEqual(error, OtherError(value: failAt + 1000))
          }
          expectEqual(seen, Array(0 ..< failAt))

          var iterator = items.makeBorrowingIterator()
            .mapError { OtherError(value: $0.value + 1000) }
          do throws(OtherError) {
            let skipped = try iterator.skip(by: failAt)
            expectEqual(skipped, failAt)
            _ = try iterator.skip(by: 1)
            expectFailure("skip(by:) did not throw")
          } catch {
            expectEqual(error, OtherError(value: failAt + 1000))
          }
        }
      }
    }
  }

  func test_mapError_never() {
    withEvery("count", in: [0, 1, 7]) { count in
      let items = CustomIterable<Int, Never>(chunkSize: 3) {
        $0 < count ? $0 : nil
      }
      do throws(TestError) {
        let actual = try items.makeBorrowingIterator()
          .mapError(to: TestError.self)
          .reduce(into: [Int]()) { $0.append($1) }
        expectEqual(actual, Array(0 ..< count))
      } catch {
        expectFailure("Unexpected error \(error)")
      }
    }
  }

  func test_Drain_reduce() {
    withEvery("count", in: [0, 1, 2, 7, 16]) { count in
      withLifetimeTracking { tracker in
        var items = RigidArray(copying: tracker.instances(for: 0 ..< count))
        let reduced = items.consumeAll().reduce([Int]()) { result, item in
          var result = result
          result.append(item.payload)
          return result
        }
        expectEqual(reduced, Array(0 ..< count))
        expectTrue(items.isEmpty)
        expectEqual(tracker.instances, 0)

        items = RigidArray(copying: tracker.instances(for: 0 ..< count))
        let reducedInto = items.consumeAll().reduce(into: [Int]()) {
          $0.append($1.payload)
        }
        expectEqual(reducedInto, Array(0 ..< count))
        expectTrue(items.isEmpty)
        expectEqual(tracker.instances, 0)
      }
      withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
        withLifetimeTracking { tracker in
          var drain = CustomDrain(count: count, chunkSize: chunkSize) {
            tracker.instance(for: $0)
          }
          let reduced = drain.reduce([Int]()) { result, item in
            var result = result
            result.append(item.payload)
            return result
          }
          expectEqual(reduced, Array(0 ..< count))
          expectEqual(tracker.instances, 0)

          drain = CustomDrain(count: count, chunkSize: chunkSize) {
            tracker.instance(for: $0)
          }
          let reducedInto = drain.reduce(into: [Int]()) {
            $0.append($1.payload)
          }
          expectEqual(reducedInto, Array(0 ..< count))
          expectEqual(tracker.instances, 0)
        }
      }
    }
  }

  func test_Drain_reduce_throwingClosure() {
    withEvery("count", in: [1, 2, 7, 16]) { count in
      withEvery("failAt", in: 0 ..< count) { failAt in
        withLifetimeTracking { tracker in
          var items = RigidArray(copying: tracker.instances(for: 0 ..< count))
          var seen: [Int] = []
          do throws(TestError) {
            _ = try items.consumeAll().reduce(0) { result, item throws(TestError) in
              seen.append(item.payload)
              if item.payload == failAt { throw TestError(value: failAt) }
              return result + item.payload
            }
            expectFailure("reduce did not throw")
          } catch {
            expectEqual(error, TestError(value: failAt))
          }
          expectEqual(seen, Array(0 ... failAt))
          expectTrue(items.isEmpty)
          expectEqual(tracker.instances, 0)

          items = RigidArray(copying: tracker.instances(for: 0 ..< count))
          seen = []
          do throws(TestError) {
            _ = try items.consumeAll().reduce(into: 0) { result, item throws(TestError) in
              seen.append(item.payload)
              if item.payload == failAt { throw TestError(value: failAt) }
              result += item.payload
            }
            expectFailure("reduce(into:) did not throw")
          } catch {
            expectEqual(error, TestError(value: failAt))
          }
          expectEqual(seen, Array(0 ... failAt))
          expectTrue(items.isEmpty)
          expectEqual(tracker.instances, 0)
        }
        withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
          withLifetimeTracking { tracker in
            var drain = CustomDrain(count: count, chunkSize: chunkSize) {
              tracker.instance(for: $0)
            }
            var seen: [Int] = []
            do throws(TestError) {
              _ = try drain.reduce(0) { result, item throws(TestError) in
                seen.append(item.payload)
                if item.payload == failAt { throw TestError(value: failAt) }
                return result + item.payload
              }
              expectFailure("reduce did not throw")
            } catch {
              expectEqual(error, TestError(value: failAt))
            }
            expectEqual(seen, Array(0 ... failAt))
            expectEqual(tracker.instances, 0)

            drain = CustomDrain(count: count, chunkSize: chunkSize) {
              tracker.instance(for: $0)
            }
            seen = []
            do throws(TestError) {
              _ = try drain.reduce(into: 0) { result, item throws(TestError) in
                seen.append(item.payload)
                if item.payload == failAt { throw TestError(value: failAt) }
                result += item.payload
              }
              expectFailure("reduce(into:) did not throw")
            } catch {
              expectEqual(error, TestError(value: failAt))
            }
            expectEqual(seen, Array(0 ... failAt))
            expectEqual(tracker.instances, 0)
          }
        }
      }
    }
  }

  func test_Drain_map() {
    withEvery("count", in: [0, 1, 2, 7, 16]) { count in
      withLifetimeTracking { tracker in
        var items = RigidArray(copying: tracker.instances(for: 0 ..< count))
        var mapped = items.consumeAll().map { $0.payload }
        expectEqual(mapped.underestimatedCount, count)
        var actual: [Int] = []
        while let next = mapped.next() {
          actual.append(next)
        }
        _ = consume mapped
        expectEqual(actual, Array(0 ..< count))
        expectTrue(items.isEmpty)
        expectEqual(tracker.instances, 0)

        items = RigidArray(copying: tracker.instances(for: 0 ..< count))
        let collected = items.consumeAll().map { $0.payload }
          .collect(into: UniqueArray<Int>.self)
        expectEqual(collected.count, count)
        for i in 0 ..< collected.count {
          expectEqual(collected[i], i)
        }
        expectTrue(items.isEmpty)
        expectEqual(tracker.instances, 0)
      }
      withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
        withLifetimeTracking { tracker in
          var drain = CustomDrain(count: count, chunkSize: chunkSize) {
            tracker.instance(for: $0)
          }
          var mapped = drain.map { $0.payload }
          var actual: [Int] = []
          while let next = mapped.next() {
            actual.append(next)
          }
          _ = consume mapped
          expectEqual(actual, Array(0 ..< count))
          expectEqual(tracker.instances, 0)

          drain = CustomDrain(count: count, chunkSize: chunkSize) {
            tracker.instance(for: $0)
          }
          let collected = drain.map { $0.payload }
            .collect(into: UniqueArray<Int>.self)
          expectEqual(collected.count, count)
          for i in 0 ..< collected.count {
            expectEqual(collected[i], i)
          }
          expectEqual(tracker.instances, 0)
        }
      }
    }
  }

  func test_Drain_map_skip() {
    withEvery("count", in: [0, 1, 2, 7, 16]) { count in
      withEvery("skip", in: 0 ... count + 1) { skip in
        withLifetimeTracking { tracker in
          var items = RigidArray(copying: tracker.instances(for: 0 ..< count))
          var mapped = items.consumeAll().map { $0.payload }
          var n = skip
          mapped.skip(by: &n)
          expectEqual(n, skip - Swift.min(skip, count))
          var actual: [Int] = []
          while let next = mapped.next() {
            actual.append(next)
          }
          _ = consume mapped
          expectEqual(actual, Array(Swift.min(skip, count) ..< count))
          expectTrue(items.isEmpty)
          expectEqual(tracker.instances, 0)
        }
        withEvery("chunkSize", in: [1, 2, 3, 16]) { chunkSize in
          withLifetimeTracking { tracker in
            let drain = CustomDrain(count: count, chunkSize: chunkSize) {
              tracker.instance(for: $0)
            }
            var mapped = drain.map { $0.payload }
            var n = skip
            mapped.skip(by: &n)
            expectEqual(n, skip - Swift.min(skip, count))
            var actual: [Int] = []
            while let next = mapped.next() {
              actual.append(next)
            }
            _ = consume mapped
            expectEqual(actual, Array(Swift.min(skip, count) ..< count))
            expectEqual(tracker.instances, 0)
          }
        }
      }
    }
  }
}

#endif
