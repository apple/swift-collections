//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2021 - 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

#if UnstableSortedCollections

#if COLLECTIONS_SINGLE_MODULE
import Collections
#else
import _CollectionsTestSupport
import SortedCollections
#endif

final class SortedDictionaryTests: CollectionTestCase {
  func test_empty() {
    let d = SortedDictionary<Int, String>()
    expectEqualElements(d, [])
    expectEqual(d.count, 0)
  }

  func test_keysWithValues_unique() {
    let items: KeyValuePairs<Int, String> = [
      3: "three",
      1: "one",
      0: "zero",
      2: "two",
    ]
    let d = SortedDictionary<Int, String>(keysWithValues: items)
    expectEqualElements(d, [
      (key: 0, value: "zero"),
      (key: 1, value: "one"),
      (key: 2, value: "two"),
      (key: 3, value: "three")
    ])
  }

  func test_keysWithValues_bulk() {
    withEvery("count", in: [0, 1, 2, 4, 8, 16, 32, 64, 128, 1024, 4096]) { count in
      let kvs = (0..<count).map { (key: $0, value: $0) }
      let sortedDictionary = SortedDictionary<Int, Int>(keysWithValues: kvs)
      expectEqual(sortedDictionary.count, count)
    }
  }

  func test_keysWithValues_duplicates() {
    let items: KeyValuePairs<Int, String> = [
      3: "three",
      1: "one",
      1: "one-1",
      0: "zero",
      3: "three-1",
      2: "two",
    ]
    let d = SortedDictionary<Int, String>(keysWithValues: items)
    expectEqualElements(d, [
      (key: 0, value: "zero"),
      (key: 1, value: "one-1"),
      (key: 2, value: "two"),
      (key: 3, value: "three-1")
    ])
  }

  func test_keysWithValues_duplicates_keepLastKey() {
    // Keys that compare equal but are distinguishable by their tag.
    struct Key: Comparable {
      var value: Int
      var tag: Int

      static func == (left: Self, right: Self) -> Bool {
        left.value == right.value
      }

      static func < (left: Self, right: Self) -> Bool {
        left.value < right.value
      }
    }

    withEvery("count", in: [1, 2, 10, 100]) { count in
      withEvery("copies", in: [2, 3]) { copies in
        // Every key appears `copies` times. Each pair carries its copy number
        // both in the tag of its key and in its value.
        let labeled: [(key: Key, value: Int)] = (0 ..< copies).flatMap { copy in
          let keys = copy.isMultiple(of: 2)
            ? Array(0 ..< count)
            : Array((0 ..< count).reversed())
          return keys.map { (key: Key(value: $0, tag: copy), value: copy) }
        }
        let unlabeled: [(Key, Int)] = labeled.map { ($0.key, $0.value) }

        withEvery("isLabeled", in: [false, true]) { isLabeled in
          let d = isLabeled
            ? SortedDictionary(keysWithValues: labeled)
            : SortedDictionary(keysWithValues: unlabeled)
          expectEqual(d.count, count)
          // The last instance of each key-value pair is the one that is kept.
          for (key, value) in d {
            expectEqual(key.tag, copies - 1)
            expectEqual(value, copies - 1)
          }
        }
      }
    }
  }

  func test_grouping_initializer() {
    let items: [String] = [
      "one", "two", "three", "four", "five",
      "six", "seven", "eight", "nine", "ten"
    ]
    let d = SortedDictionary<Int, [String]>(grouping: items, by: { $0.count })
    expectEqualElements(d, [
      (key: 3, value: ["one", "two", "six", "ten"]),
      (key: 4, value: ["four", "five", "nine"]),
      (key: 5, value: ["three", "seven", "eight"]),
    ])
  }

  func test_ExpressibleByDictionaryLiteral() {
    let d0: SortedDictionary<Int, String> = [:]
    expectTrue(d0.isEmpty)

    let d1: SortedDictionary<Int, String> = [
      1: "one",
      2: "two",
      3: "three",
      4: "four",
    ]
    expectEqualElements(d1.map { $0.key }, [1, 2, 3, 4])
    expectEqualElements(d1.map { $0.value }, ["one", "two", "three", "four"])
  }

  func test_counts() {
    withEvery("count", in: 0 ..< 30) { count in
      withLifetimeTracking { tracker in
        let (d, _) = tracker.sortedDictionary(keys: 0 ..< count)
        expectEqual(d.isEmpty, count == 0)
        expectEqual(d.count, count)
        expectEqual(d.underestimatedCount, count)
      }
    }
  }

  func test_formIndexOffsetBy() {
    withEvery("count", in: [0, 1, 5, 6, 17, 18, 29, 30, 53, 54]) { count in
      withEvery("isBulk", in: [false, true]) { isBulk in
        withLifetimeTracking { tracker in
          let (inserted, kvs) = tracker.sortedDictionary(keys: 0 ..< count)
          let dictionary = isBulk
            ? SortedDictionary(sortedKeysWithValues: kvs)
            : inserted
          let keys = dictionary.keys
          let values = dictionary.values
          let indices = Array(dictionary.indices) + [dictionary.endIndex]
          withEvery("offset", in: 0 ... count) { offset in
            withEvery("distance", in: -offset ... count - offset) { distance in
              let start = indices[offset]
              var index = start
              dictionary.formIndex(&index, offsetBy: distance)
              var keyIndex = start
              keys.formIndex(&keyIndex, offsetBy: distance)
              var valueIndex = start
              values.formIndex(&valueIndex, offsetBy: distance)
              if offset + distance < count {
                let (key, value) = kvs[offset + distance]
                expectEqual(dictionary[index].key, key)
                expectEqual(dictionary[index].value, value)
                expectEqual(keys[keyIndex], key)
                expectEqual(values[valueIndex], value)
              }
              let expected = kvs[(offset + distance)...]
                .map { (key: $0, value: $1) }
              expectEqualElements(dictionary[index...], expected)
              expectEqualElements(dictionary[keyIndex...], expected)
              expectEqualElements(dictionary[valueIndex...], expected)
            }
          }
        }
      }
    }
  }

  func test_bidirectionalCollection() {
    withEvery("count", in: [1, 2, 4, 8, 16, 32, 64]) { count in
      withLifetimeTracking { tracker in
        let (d, kvs) = tracker.sortedDictionary(keys: 0 ..< count)

        checkBidirectionalCollection(
          d,
          expectedContents: kvs,
          by: { $0.key == $1.key && $0.value == $1.value }
        )
      }
    }
  }

  func test_keys_bidirectionalCollection() {
    withEvery("count", in: [0, 1, 5, 6, 17, 18]) { count in
      withLifetimeTracking { tracker in
        let (d, kvs) = tracker.sortedDictionary(keys: 0 ..< count)

        checkBidirectionalCollection(
          d.keys,
          expectedContents: kvs.map { key, _ in key }
        )
      }
    }
  }

  func test_values_bidirectionalCollection() {
    withEvery("count", in: [0, 1, 5, 6, 17, 18]) { count in
      withLifetimeTracking { tracker in
        let (d, kvs) = tracker.sortedDictionary(keys: 0 ..< count)

        checkBidirectionalCollection(
          d.values,
          expectedContents: kvs.map { _, value in value }
        )
      }
    }
  }

  func test_orderedInsertion() {
    withEvery("count", in: [0, 1, 2, 3, 4, 8, 16, 64]) { count in
      var sortedDictionary: SortedDictionary<Int, Int> = [:]

      for i in 0..<count {
        sortedDictionary[i] = i * 2
      }

      expectEqual(sortedDictionary.count, count)
      expectEqual(sortedDictionary.underestimatedCount, count)
      expectEqual(sortedDictionary.isEmpty, count == 0)

      for i in 0..<count {
        expectEqual(sortedDictionary[i], i * 2)
      }
    }
  }

  func test_reversedInsertion() {
    withEvery("count", in: [0, 1, 2, 3, 4, 8, 16, 64]) { count in
      var sortedDictionary: SortedDictionary<Int, Int> = [:]

      for i in (0..<count).reversed() {
        sortedDictionary[i] = i * 2
      }

      expectEqual(sortedDictionary.count, count)
      expectEqual(sortedDictionary.underestimatedCount, count)
      expectEqual(sortedDictionary.isEmpty, count == 0)

      for i in 0..<count {
        expectEqual(sortedDictionary[i], i * 2)
      }
    }
  }

  func test_arbitraryInsertion() {
    withEvery("count", in: [0, 1, 2, 3, 4, 8, 16, 64]) { count in
      for i in 0...count {
        let kvs = (0..<count).map { (key: $0 * 2 + 1, value: $0) }
        var sortedDictionary = SortedDictionary<Int, Int>(keysWithValues: kvs)
        sortedDictionary[i * 2] = -i

        var comparison = Array(kvs)
        comparison.insert((key: i * 2, value: -i), at: i)

        expectEqualElements(comparison, sortedDictionary)
      }
    }
  }

  func test_subscriptSet() {
    withEvery("count", in: [1, 2, 4, 8, 16, 32, 64, 512]) { count in
      var sortedDictionary: SortedDictionary<Int, Int> = [:]

      for i in 0..<count {
        sortedDictionary[i] = i
        sortedDictionary[i] = -sortedDictionary[i]!
      }

      for i in 0..<count {
        expectEqual(sortedDictionary[i], -i)
      }
    }
  }

  func test_assigningEqualKey_keepsExistingKey() {
    // Keys that compare equal but are distinguishable by their tag.
    struct Key: Comparable {
      var value: Int
      var tag: Int

      static func == (left: Self, right: Self) -> Bool {
        left.value == right.value
      }

      static func < (left: Self, right: Self) -> Bool {
        left.value < right.value
      }
    }

    let operations = [
      "subscript(_:)", "subscript(_:default:)", "updateValue(_:forKey:)",
    ]
    withEvery("count", in: [1, 2, 4, 8, 16, 32, 64]) { count in
      withEvery("offset", in: 0 ..< count) { offset in
        withEvery("operation", in: operations) { operation in
          var d = SortedDictionary(
            keysWithValues: (0 ..< count).map { (Key(value: $0, tag: 0), $0) })
          let key = Key(value: offset, tag: 1)
          switch operation {
          case "subscript(_:)":
            d[key] = -1
          case "subscript(_:default:)":
            d[key, default: 0] = -1
          default:
            expectEqual(d.updateValue(-1, forKey: key), offset)
          }
          expectEqual(d.count, count)
          // Like `Dictionary`, keep the existing key and replace the value.
          let element = d[d.index(d.startIndex, offsetBy: offset)]
          expectEqual(element.key.tag, 0)
          expectEqual(element.value, -1)
        }
      }
    }
  }

  func test_modifyValue_forKey_default_closure_update() {
    withEvery("count", in: 0 ..< 30) { count in
      withEvery("offset", in: 0 ..< count) { offset in
        withEvery("isShared", in: [false, true]) { isShared in
          withLifetimeTracking { tracker in
            var (d, kvs) = tracker.sortedDictionary(keys: 0 ..< count)
            let replacement = tracker.instance(for: -1)
            let fallback = tracker.instance(for: -2)
            withHiddenCopies(if: isShared, of: &d) { d in
              let (key, expectedValue) = kvs[offset]
              d.modifyValue(forKey: key, default: fallback) { value in
                expectEqual(value, expectedValue)
                value = replacement
              }
              kvs[offset].1 = replacement
              withEvery("kv", in: kvs) { (k, v) in
                let actualValue = d[k]
                expectEqual(actualValue, v)
              }
            }
          }
        }
      }
    }
  }

  func test_modifyValue_forKey_default_closure_insert() {
    withEvery("count", in: 0 ..< 30) { count in
      withEvery("isShared", in: [false, true]) { isShared in
        withLifetimeTracking { tracker in
          let keys = tracker.instances(for: 0 ..< count)
          let values = tracker.instances(for: (0 ..< count).map { 100 + $0 })
          var d: SortedDictionary<LifetimeTracked<Int>, LifetimeTracked<Int>> = [:]
          let fallback = tracker.instance(for: -2)
          withEvery("offset", in: 0 ..< count) { offset in
            withHiddenCopies(if: isShared, of: &d) { d in
              let key = keys[offset]
              d.modifyValue(forKey: key, default: fallback) { value in
                expectEqual(value, fallback)
                value = values[offset]
              }
              expectEqual(d.count, offset + 1)
              withEvery("i", in: 0 ... offset) { i in
                let v = d[keys[i]]
                expectEqual(v, values[i])
              }
            }
          }
        }
      }
    }
  }

  func test_modifyValue_forKey_default_throwing() {
    // A throwing `body` must leave the dictionary as it was.
    // (https://github.com/apple/swift-collections/issues/898)
    struct Boom: Error {}

    withEvery("count", in: 0 ..< 30) { count in
      withEvery("isShared", in: [false, true]) { isShared in
        withEvery("key", in: -1 ... count) { key in
          var d = SortedDictionary(keysWithValues: (0 ..< count).map { ($0, 100 + $0) })
          withHiddenCopies(if: isShared, of: &d) { d in
            do {
              try d.modifyValue(forKey: key, default: -1) { value in
                value = -2
                throw Boom()
              }
              expectTrue(false, "modifyValue should have thrown")
            } catch {
              expectTrue(error is Boom)
            }
            expectEqual(d.count, count)
            expectEqualElements(d.keys, Array(0 ..< count))
            if key < 0 || key >= count {
              expectNil(d[key])
            }
          }
        }
      }
    }
  }

  func test_repeatedRemoveAtIndex() {
    // Removing by index has to keep rebalancing the tree, or a leaf eventually
    // runs out of elements. (https://github.com/apple/swift-collections/issues/809)
    func pickFirst(_ count: Int) -> Int { 0 }
    func pickLast(_ count: Int) -> Int { count - 1 }
    func pickMiddle(_ count: Int) -> Int { count / 2 }

    withEvery("count", in: 0 ..< 60) { count in
      withEvery("pick", in: [pickFirst, pickLast, pickMiddle]) { pick in
        var sorted = SortedDictionary(keysWithValues: (0 ..< count).map { ($0, $0 * 2) })
        var comparisonKeys = Array(0 ..< count)

        while !comparisonKeys.isEmpty {
          let offset = pick(comparisonKeys.count)
          let removed = sorted.remove(at: sorted.index(sorted.startIndex, offsetBy: offset))
          let key = comparisonKeys.remove(at: offset)

          expectEqual(removed.key, key)
          expectEqual(removed.value, key * 2)
          expectEqual(sorted.count, comparisonKeys.count)
          expectEqualElements(sorted.map { $0.key }, comparisonKeys)
          expectEqualElements(sorted.map { $0.value }, comparisonKeys.map { $0 * 2 })
        }
      }
    }
  }

  func test_modifySubscriptRemoval() {
    func modify(_ value: inout Int?, setTo newValue: Int?) {
      value = newValue
    }

    withEvery("count", in: [1, 2, 4, 8, 16, 32, 64, 512]) { count in
      let kvs = (0..<count).map { (key: $0, value: -$0) }

      withEvery("key", in: 0..<count) { key in
        var d = SortedDictionary<Int, Int>(keysWithValues: kvs)

        withEvery("isShared", in: [false, true]) { isShared in
          withHiddenCopies(if: isShared, of: &d) { d in
            modify(&d[key], setTo: nil)
            var comparisonKeys = Array(0..<count)
            comparisonKeys.remove(at: key)

            expectEqual(d.count, count - 1)
            expectEqualElements(d.map { $0.key }, comparisonKeys)
          }
        }
      }
    }
  }

  func test_modifySubscriptRemovalOfRootKey() {
    // In debug builds, leaves hold up to 5 keys and internal nodes up to 4.
    var d = SortedDictionary<Int, Int>()
    for i in 0 ..< 6 { d[i] = i }  // root [2], leaves [0, 1] and [3, 4, 5]
    d[5] = nil  // both leaves now hold the minimum of 2 keys

    // Removing the root key merges the root's only two children.
    let removed = d[2].take()
    expectEqual(removed, 2)
    expectEqual(d.count, 4)
    expectEqualElements(d.map { $0.key }, [0, 1, 3, 4])

    d[2] = 2
    expectEqualElements(d.map { $0.key }, [0, 1, 2, 3, 4])
  }

  func test_modifySubscriptInsertUpdate() {
    func modify(_ value: inout Int?, setTo newValue: Int?) {
      value = newValue
    }

    withEvery("count", in: [1, 2, 4, 8, 16, 32, 64, 512]) { count in
      withEvery("isShared", in: [false, true]) { isShared in
        var d: SortedDictionary<Int, Int> = [:]

        withHiddenCopies(if: isShared, of: &d) { d in
          for i in 0..<count {
            modify(&d[i], setTo: i)
            modify(&d[i], setTo: -i)
          }

          for i in 0..<count {
            expectEqual(d[i], -i)
          }
        }
      }
    }
  }

  func test_Equatable_Hashable() {
    let evens = stride(from: 0, to: 42, by: 2).map { ($0, $0 / 2) }
    let keyChanged = evens.map { key, value in (key == 20 ? 21 : key, value) }
    let valueChanged = evens.map { key, value in (key, key == 20 ? -1 : value) }
    let classes: [[SortedDictionary<Int, Int>]] = [
      [[:]],
      [[0: 0]],
      [[0: 1]],
      [[1: 0]],
      [
        SortedDictionary(sortedKeysWithValues: evens),
        SortedDictionary(keysWithValues: evens),
      ],
      [SortedDictionary(sortedKeysWithValues: keyChanged)],
      [SortedDictionary(sortedKeysWithValues: valueChanged)],
    ]
    checkHashable(equivalenceClasses: classes)
  }

  func test_keys_Equatable_Hashable() {
    let left: SortedDictionary = [
      1: "one",
      2: "two",
      3: "three",
    ]
    let rightEqual: SortedDictionary = [
      3: "trois",
      1: "un",
      2: "deux",
    ]
    let rightUnequal: SortedDictionary = [
      1: "one",
      2: "two",
      4: "four",
    ]

    expectEqual(left.keys, left.keys)
    expectEqual(left.keys, rightEqual.keys)
    expectNotEqual(left.keys, rightUnequal.keys)

    let evens = stride(from: 0, to: 42, by: 2).map { ($0, "\($0)") }
    let keyChanged = evens.map { key, value in (key == 20 ? 21 : key, value) }

    checkHashable(equivalenceClasses: [
      [SortedDictionary<Int, String>().keys, SortedDictionary<Int, String>().keys],
      [left.keys, rightEqual.keys],
      [rightUnequal.keys],
      [
        SortedDictionary(sortedKeysWithValues: evens).keys,
        SortedDictionary(keysWithValues: evens.map { key, _ in (key, "") }).keys,
      ],
      [SortedDictionary(sortedKeysWithValues: keyChanged).keys],
    ])
  }

  func test_values_Equatable_Hashable() {
    let left: SortedDictionary = [
      1: "one",
      2: "two",
      3: "three",
    ]
    let rightEqual: SortedDictionary = [
      1: "one",
      2: "two",
      3: "three",
    ]
    let rightUnequal: SortedDictionary = [
      1: "one",
      2: "two",
      3: "trois",
    ]

    expectEqual(left.values, left.values)
    expectEqual(left.values, rightEqual.values)
    expectNotEqual(left.values, rightUnequal.values)

    let evens = stride(from: 0, to: 42, by: 2).map { ($0, "\($0)") }
    let valueChanged = evens.map { key, value in (key, key == 20 ? "" : value) }

    checkHashable(equivalenceClasses: [
      [SortedDictionary<Int, String>().values, SortedDictionary<Int, String>().values],
      [left.values, rightEqual.values],
      [rightUnequal.values],
      [
        SortedDictionary(sortedKeysWithValues: evens).values,
        SortedDictionary(keysWithValues: evens.map { key, value in (key + 1, value) }).values,
      ],
      [SortedDictionary(sortedKeysWithValues: valueChanged).values],
    ])
  }

  func test_subSequence_Equatable_Hashable() {
    let left: SortedDictionary = [
      1: "one",
      2: "two",
      3: "three",
      4: "four",
    ]
    let rightEqual: SortedDictionary = [
      1: "one",
      2: "two",
      3: "three",
      4: "four",
    ]
    let rightUnequal: SortedDictionary = [
      1: "one",
      2: "two",
      3: "trois",
      4: "four",
    ]

    let leftSlice = left[left.index(after: left.startIndex)..<left.index(before: left.endIndex)]
    let rightEqualSlice = rightEqual[
      rightEqual.index(after: rightEqual.startIndex)
        ..< rightEqual.index(before: rightEqual.endIndex)
    ]
    let rightUnequalSlice = rightUnequal[
      rightUnequal.index(after: rightUnequal.startIndex)
        ..< rightUnequal.index(before: rightUnequal.endIndex)
    ]

    expectEqual(leftSlice, leftSlice)
    expectEqual(leftSlice, rightEqualSlice)
    expectNotEqual(leftSlice, rightUnequalSlice)

    let pairs = (0 ..< 40).map { ($0, "\($0)") }
    let bulk = SortedDictionary(sortedKeysWithValues: pairs)
    let inserted = SortedDictionary(keysWithValues: pairs)
    let valueChanged = SortedDictionary(
      sortedKeysWithValues: pairs.map { key, value in (key, key == 20 ? "" : value) })
    let keysShifted = SortedDictionary(
      sortedKeysWithValues: pairs.map { key, value in (key + 1, value) })

    let classes: [[SortedDictionary<Int, String>.SubSequence]] = [
      [left.prefix(0), SortedDictionary<Int, String>()[...]],
      [leftSlice, rightEqualSlice],
      [rightUnequalSlice],
      [
        bulk.dropFirst(10).prefix(20),
        inserted.dropFirst(10).prefix(20),
        SortedDictionary(sortedKeysWithValues: pairs[10 ..< 30])[...],
      ],
      [valueChanged.dropFirst(10).prefix(20)],
      [keysShifted.dropFirst(10).prefix(20)],
    ]
    checkHashable(equivalenceClasses: classes)
  }

  func test_subSequence_bidirectionalCollection() {
    withEvery("count", in: [0, 1, 5, 6, 17, 18, 29, 30, 53, 54, 149, 150]) { count in
      withEvery("isBulk", in: [false, true]) { isBulk in
        withLifetimeTracking { tracker in
          let (inserted, kvs) = tracker.sortedDictionary(keys: 0 ..< count)
          let dictionary = isBulk
            ? SortedDictionary(sortedKeysWithValues: kvs)
            : inserted
          let indices = Array(dictionary.indices) + [dictionary.endIndex]
          let lengths = Set([0, 1, 8].map { min($0, count) }).sorted()
          withEvery("length", in: lengths) { length in
            let starts = Set([0, (count - length) / 2, count - length]).sorted()
            withEvery("start", in: starts) { start in
              let end = start + length
              checkBidirectionalCollection(
                dictionary[indices[start] ..< indices[end]],
                expectedContents: Array(kvs[start ..< end]),
                by: { $0.key == $1.key && $0.value == $1.value })
            }
          }
        }
      }
    }
  }

  func test_Encodable() throws {
    let d1: SortedDictionary<Int, Int> = [:]
    let v1: MinimalEncoder.Value = .array([])
    expectEqual(try MinimalEncoder.encode(d1), v1)

    let d2: SortedDictionary<Int, Int> = [2: 3, 0: 1]
    let v2: MinimalEncoder.Value =
      .array([.int(0), .int(1), .int(2), .int(3)])
    expectEqual(try MinimalEncoder.encode(d2), v2)

    let d3 = SortedDictionary(
      keysWithValues: (0 ..< 100).map { ($0, 100 * $0) })
    let v3: MinimalEncoder.Value =
      .array((0 ..< 100).flatMap { [.int($0), .int(100 * $0)] })
    expectEqual(try MinimalEncoder.encode(d3), v3)
  }

  /// A type that can be encoded but not decoded.
  struct EncodableOnly: Comparable, Encodable {
    var value: Int

    static func < (left: Self, right: Self) -> Bool {
      left.value < right.value
    }

    func encode(to encoder: Encoder) throws {
      var container = encoder.singleValueContainer()
      try container.encode(value)
    }
  }

  func test_Encodable_withoutDecodable() throws {
    let d = SortedDictionary(
      keysWithValues: (0 ..< 100).map {
        (EncodableOnly(value: $0), EncodableOnly(value: 100 * $0))
      })
    let v: MinimalEncoder.Value =
      .array((0 ..< 100).flatMap { [.int($0), .int(100 * $0)] })
    expectEqual(try MinimalEncoder.encode(d), v)
  }

  func test_Decodable() throws {
    typealias SD = SortedDictionary<Int, Int>
    let d1: SD = [:]
    let v1: MinimalEncoder.Value = .array([])
    expectEqual(try MinimalDecoder.decode(v1, as: SD.self), d1)

    let d2: SD = [0: 1, 2: 3]
    let v2: MinimalEncoder.Value =
      .array([.int(0), .int(1), .int(2), .int(3)])
    expectEqual(try MinimalDecoder.decode(v2, as: SD.self), d2)

    let d3 = SortedDictionary(
      keysWithValues: (0 ..< 100).map { ($0, 100 * $0) })
    let v3: MinimalEncoder.Value =
      .array((0 ..< 100).flatMap { [.int($0), .int(100 * $0)] })
    expectEqual(try MinimalDecoder.decode(v3, as: SD.self), d3)

    let v4: MinimalEncoder.Value = .array([.int(0), .int(1), .int(2)])
    expectThrows(try MinimalDecoder.decode(v4, as: SD.self)) { error in
      guard case DecodingError.dataCorrupted(let context) = error else {
        expectFailure("Unexpected error \(error)")
        return
      }
      expectEqual(
        context.debugDescription,
        "Unkeyed container reached end before value in key-value pair")
    }

    // Keys that repeat or go down are rejected.
    try withEvery("key", in: [0, 1]) { key in
      let v: MinimalEncoder.Value =
        .array([.int(1), .int(1), .int(key), .int(2)])
      expectThrows(try MinimalDecoder.decode(v, as: SD.self)) { error in
        guard case DecodingError.dataCorrupted(let context) = error else {
          expectFailure("Unexpected error \(error)")
          return
        }
        expectEqual(context.debugDescription, "Decoded elements out of order")
      }
    }
  }
}

#endif
