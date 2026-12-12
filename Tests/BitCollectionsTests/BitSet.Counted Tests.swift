//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2022 - 2026 Apple Inc. and the Swift project authors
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
import BitCollections
import OrderedCollections
#endif

extension BitSet.Counted: SetAPIExtras {
  public mutating func update(_ member: Int, at index: Index) -> Int {
    fatalError("Not this one though")
  }
}

extension BitSet.Counted: SortedCollectionAPIChecker {}

final class BitSetCountedTests: CollectionTestCase {
  func test_bitPattern_initializer() {
    let s1 = BitSet.Counted(bitPattern: 42 as UInt8)
    expectEqualElements(s1, [1, 3, 5])
    expectEqual(s1.count, 3)

    let s2 = BitSet.Counted(bitPattern: -1 as Int8)
    expectEqualElements(s2, 0 ..< 8)
    expectEqual(s2.count, 8)

    let s3 = BitSet.Counted(bitPattern: -2 as Int16)
    expectEqualElements(s3, 1 ..< 16)
    expectEqual(s3.count, 15)
  }

  func test_member_range_subscript() {
    let bits: BitSet.Counted = [2, 5, 6, 8, 9]
    expectEqualElements(bits[members: 3 ..< 7], [5, 6])
    expectEqualElements(bits[members: ...Int.max], [2, 5, 6, 8, 9])
    expectEqualElements(bits[members: 6 ... Int.max], [6, 8, 9])
  }

  func test_collection_strides() {
    withEvery("stride", in: [1, 2, 3, 5, 7, 8, 11, 13, 63, 79, 300]) { stride in
      withEvery("count", in: [0, 1, 2, 5, 10, 20, 25]) { count in
        let input = Swift.stride(from: 0, to: stride * count, by: stride)
        let expected = Array(input)
        let actual = BitSet.Counted(input)
        checkBidirectionalCollection(actual, expectedContents: expected)
      }
    }
  }

  func test_hashable() {
    let classes: [[BitSet.Counted]] = [
      [[], BitSet().counted, BitSet.Counted(words: [0, 0])],
      [[1], BitSet([1]).counted, BitSet.Counted(words: [2, 0])],
      [[2], BitSet.Counted(bitPattern: 4 as UInt8)],
      [[1, 5, 10], [10, 5, 1], BitSet.Counted([10, 1, 5, 1, 10])],
      [[1, 5, 11], [11, 5, 1]],
      [[1, 5, 100], [100, 5, 1]],
      [[1, 100, 200], [200, 100, 1]],
      [[1, 101, 200], [200, 101, 1]],
      [[63, 64], BitSet(0 ..< 65).counted.subtracting(0 ..< 63)],
    ]
    checkHashable(equivalenceClasses: classes)
  }

  func test_union() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 3 ..< 7
    let exp = 1 ..< 7
    expectEqualElements(a.union(BitSet.Counted(b)), exp)
    expectEqualElements(a.union(BitSet(b)), exp)
    expectEqualElements(a.union(b), exp)
    expectEqualElements(a.union(Set(b)), exp)
  }

  func test_intersection() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 3 ..< 7
    let exp = 3 ..< 5
    expectEqualElements(a.intersection(BitSet.Counted(b)), exp)
    expectEqualElements(a.intersection(BitSet(b)), exp)
    expectEqualElements(a.intersection(b), exp)
    expectEqualElements(a.intersection(Set(b)), exp)
  }

  func test_symmetricDifference() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 3 ..< 7
    let exp = [1, 2, 5, 6]
    expectEqualElements(a.symmetricDifference(BitSet.Counted(b)), exp)
    expectEqualElements(a.symmetricDifference(BitSet(b)), exp)
    expectEqualElements(a.symmetricDifference(b), exp)
    expectEqualElements(a.symmetricDifference(Set(b)), exp)
  }

  func test_subtracting() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 3 ..< 7
    let exp = [1, 2]
    expectEqualElements(a.subtracting(BitSet.Counted(b)), exp)
    expectEqualElements(a.subtracting(BitSet(b)), exp)
    expectEqualElements(a.subtracting(b), exp)
    expectEqualElements(a.subtracting(Set(b)), exp)
  }

  func test_formUnion() {
    func check<S: Sequence>(
      _ expected: S,
      _ body: (inout BitSet.Counted) -> Void,
      file: StaticString = #filePath,
      line: UInt = #line
    ) where S.Element == Int {
      var a: BitSet.Counted = [1, 2, 3, 4]

      body(&a)
      expectEqualElements(a, expected, file: file, line: line)
    }

    let b = 3 ..< 7
    let exp = 1 ..< 7
    check(exp) { $0.formUnion(BitSet.Counted(b)) }
    check(exp) { $0.formUnion(BitSet(b)) }
    check(exp) { $0.formUnion(b) }
    check(exp) { $0.formUnion(Set(b)) }
  }

  func test_formIntersection() {
    func check<S: Sequence>(
      _ expected: S,
      _ body: (inout BitSet.Counted) -> Void,
      file: StaticString = #filePath,
      line: UInt = #line
    ) where S.Element == Int {
      var a: BitSet.Counted = [1, 2, 3, 4]

      body(&a)
      expectEqualElements(a, expected, file: file, line: line)
    }

    let b = 3 ..< 7
    let exp = 3 ..< 5
    check(exp) { $0.formIntersection(BitSet.Counted(b)) }
    check(exp) { $0.formIntersection(BitSet(b)) }
    check(exp) { $0.formIntersection(b) }
    check(exp) { $0.formIntersection(Set(b)) }
  }

  func test_formSymmetricDifference() {
    func check<S: Sequence>(
      _ expected: S,
      _ body: (inout BitSet.Counted) -> Void,
      file: StaticString = #filePath,
      line: UInt = #line
    ) where S.Element == Int {
      var a: BitSet.Counted = [1, 2, 3, 4]

      body(&a)
      expectEqualElements(a, expected, file: file, line: line)
    }

    let b = 3 ..< 8
    let exp = [1, 2, 5, 6, 7]
    check(exp) { $0.formSymmetricDifference(BitSet.Counted(b)) }
    check(exp) { $0.formSymmetricDifference(BitSet(b)) }
    check(exp) { $0.formSymmetricDifference(b) }
    check(exp) { $0.formSymmetricDifference(Set(b)) }
  }

  func test_subtract() {
    func check<S: Sequence>(
      _ expected: S,
      _ body: (inout BitSet.Counted) -> Void,
      file: StaticString = #filePath,
      line: UInt = #line
    ) where S.Element == Int {
      var a: BitSet.Counted = [1, 2, 3, 4]

      body(&a)
      expectEqualElements(a, expected, file: file, line: line)
    }

    let b = 3 ..< 7
    let exp = [1, 2]
    check(exp) { $0.subtract(BitSet.Counted(b)) }
    check(exp) { $0.subtract(BitSet(b)) }
    check(exp) { $0.subtract(b) }
    check(exp) { $0.subtract(Set(b)) }
  }

  func test_isEqual() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 1 ..< 5
    expectTrue(a.isEqualSet(to: BitSet.Counted(b)))
    expectTrue(a.isEqualSet(to: BitSet(b)))
    expectTrue(a.isEqualSet(to: b))
    expectTrue(a.isEqualSet(to: Set(b)))
    expectTrue(a.isEqualSet(to: [4, 1, 1, 2, 3, 3, 4] as [Int]))

    let c = 2 ..< 7
    expectFalse(a.isEqualSet(to: BitSet.Counted(c)))
    expectFalse(a.isEqualSet(to: BitSet(c)))
    expectFalse(a.isEqualSet(to: c))
    expectFalse(a.isEqualSet(to: Set(c)))

    // A range whose count overflows Int must not trap.
    expectFalse(a.isEqualSet(to: -1 ..< Int.max))
  }

  func test_isSubset() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 1 ..< 6
    expectTrue(a.isSubset(of: BitSet.Counted(b)))
    expectTrue(a.isSubset(of: BitSet(b)))
    expectTrue(a.isSubset(of: b))
    expectTrue(a.isSubset(of: Set(b)))

    let c = 2 ..< 4
    expectFalse(a.isSubset(of: BitSet.Counted(c)))
    expectFalse(a.isSubset(of: BitSet(c)))
    expectFalse(a.isSubset(of: c))
    expectFalse(a.isSubset(of: Set(c)))

    // A range whose count overflows Int must not trap.
    expectTrue(a.isSubset(of: -1 ..< Int.max))
  }

  func test_isSuperset() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 2 ..< 5
    expectTrue(a.isSuperset(of: BitSet.Counted(b)))
    expectTrue(a.isSuperset(of: BitSet(b)))
    expectTrue(a.isSuperset(of: b))
    expectTrue(a.isSuperset(of: Set(b)))

    let c = 2 ..< 8
    expectFalse(a.isSuperset(of: BitSet.Counted(c)))
    expectFalse(a.isSuperset(of: BitSet(c)))
    expectFalse(a.isSuperset(of: c))
    expectFalse(a.isSuperset(of: Set(c)))

    // A range whose count overflows Int must not trap.
    expectFalse(a.isSuperset(of: -1 ..< Int.max))
  }

  func test_isStrictSubset() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 1 ..< 6
    expectTrue(a.isStrictSubset(of: BitSet.Counted(b)))
    expectTrue(a.isStrictSubset(of: BitSet(b)))
    expectTrue(a.isStrictSubset(of: b))
    expectTrue(a.isStrictSubset(of: Set(b)))

    let c = 1 ..< 5
    expectFalse(a.isStrictSubset(of: BitSet.Counted(c)))
    expectFalse(a.isStrictSubset(of: BitSet(c)))
    expectFalse(a.isStrictSubset(of: c))
    expectFalse(a.isStrictSubset(of: Set(c)))

    // A range whose count overflows Int must not trap.
    expectTrue(a.isStrictSubset(of: Int.min ..< 5))
  }

  func test_isStrictSuperset() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 2 ..< 5
    expectTrue(a.isStrictSuperset(of: BitSet.Counted(b)))
    expectTrue(a.isStrictSuperset(of: BitSet(b)))
    expectTrue(a.isStrictSuperset(of: b))
    expectTrue(a.isStrictSuperset(of: Set(b)))

    let c = 1 ..< 5
    expectFalse(a.isStrictSuperset(of: BitSet.Counted(c)))
    expectFalse(a.isStrictSuperset(of: BitSet(c)))
    expectFalse(a.isStrictSuperset(of: c))
    expectFalse(a.isStrictSuperset(of: Set(c)))

    // A range whose count overflows Int must not trap.
    expectFalse(a.isStrictSuperset(of: -1 ..< Int.max))
  }

  func test_update() {
    let count = 100
    withEvery("seed", in: 0 ..< 10) { seed in
      var rng = RepeatableRandomNumberGenerator(seed: seed)
      var actual: BitSet.Counted = []
      var expected: Set<Int> = []
      let input = (0 ..< count).shuffled(using: &rng)
      withEvery("i", in: input.indices) { i in
        let v = input[i]
        // Inserting a new member.
        expectEqual(actual.update(with: v), expected.update(with: v))
        expectEqual(actual.count, expected.count)
        // Updating an existing member must not change the count.
        expectEqual(actual.update(with: v), expected.update(with: v))
        expectEqual(actual.count, expected.count)
        if i % 25 == 0 {
          expectEqualElements(actual, expected.sorted())
        }
      }
      expectEqualElements(actual, expected.sorted())
      expectEqual(actual.count, expected.count)
    }
  }

  func test_count_after_random_mutations() {
    let values = [0, 1, 2, 3, 63, 64, 65, 127, 128, 4095, 4096]
    withEvery("seed", in: 0 ..< 10) { seed in
      var rng = RepeatableRandomNumberGenerator(seed: seed)
      var actual: BitSet.Counted = []
      var expected: Set<Int> = []
      withEvery("step", in: 0 ..< 100) { _ in
        let value = values.randomElement(using: &rng)!
        switch Int.random(in: 0 ..< 8, using: &rng) {
        case 0:
          expectTrue(actual.insert(value) == expected.insert(value))
        case 1:
          expectEqual(actual.update(with: value), expected.update(with: value))
        case 2:
          expectEqual(actual.remove(value), expected.remove(value))
        case 3:
          actual[member: value] = true
          expected.insert(value)
        case 4:
          actual[member: value] = false
          expected.remove(value)
        case 5:
          if let index = actual.firstIndex(of: value) {
            expectEqual(actual.remove(at: index), expected.remove(value))
          }
        case 6:
          actual.uncounted[member: value].toggle()
          if expected.remove(value) == nil { expected.insert(value) }
        default:
          let removed = actual.uncounted.counted.remove(value)
          expectEqual(removed, expected.remove(value))
        }
        expectEqual(actual.count, expected.count)
        expectEqualElements(actual.uncounted, expected.sorted())
      }
    }
  }

  func test_isDisjoint() {
    let a: BitSet.Counted = [1, 2, 3, 4]

    let b = 5 ..< 10
    expectTrue(a.isDisjoint(with: BitSet.Counted(b)))
    expectTrue(a.isDisjoint(with: BitSet(b)))
    expectTrue(a.isDisjoint(with: b))
    expectTrue(a.isDisjoint(with: Set(b)))

    let c = 4 ..< 10
    expectFalse(a.isDisjoint(with: BitSet.Counted(c)))
    expectFalse(a.isDisjoint(with: BitSet(c)))
    expectFalse(a.isDisjoint(with: c))
    expectFalse(a.isDisjoint(with: Set(c)))
  }
}

extension BitSetCountedTests {
  func test_SetAlgebraConformance() {
    let models: [Set<Int>] = [
      [],
      [0],
      [1],
      [0, 1, 2, 3],
      [5, 17, 42],
      [0, 63, 64, 65, 127, 128],
      [3, 5, 17, 42, 99],
    ]
    checkSetAlgebra(models.map { BitSet.Counted($0) }, models: models)
  }
}
