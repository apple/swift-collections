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

extension _HTable {
  @usableFromInline
  package mutating func migrateItems_Small(
    from source: inout _HTable,
    migrator: (Bucket, Bucket) -> Void
  ) {
    assert(self.isEmpty)
    assert(self.isSmall)
    assert(source.count <= self.capacity)
    guard !source.isEmpty else { return }

    // Let's reverse the order of members, to emphasize that this is not an
    // ordered container.
    let c = source.count
    unsafe self._count = c
    self._maxProbeLength = c
    var dst = Bucket(offset: c)
    var it = source.makeBucketIterator()
    while let next = it.nextOccupiedRegion() {
      var src = next.lowerBound
      while src != next.upperBound {
        dst._offset &-= 1
        migrator(src, dst)
        src._offset &+= 1
      }
    }
    source.clear()
  }

  @inlinable
  package mutating func migrateItems_Large(
    from source: inout _HTable,
    selector: (Bucket) -> Int,
    finalizer: (Bucket) -> Void,
  ) {
    assert(self.isEmpty)
    assert(!self.isSmall)
    assert(source.count <= self.capacity)
    guard !source.isEmpty else { return }

    // Move & rehash items one by one.
    if source.isSmall {
      // Small tables keep their items in a contiguous prefix of buckets.
      for i in 0 ..< source.count {
        let dst = self._claimFreeBucket(
          forHashValue: selector(Bucket(offset: i)))!
        finalizer(dst)
      }
      source.clear()
      return
    }
    // In large tables, find items by scanning control bytes eight at a time.
    let bytes = unsafe source._controlBytes.unsafelyUnwrapped
    let n = Int(bitPattern: source.bucketCount)
    var k = 0
    while k < n {
      var occupied = unsafe Group(bytes + k).bits & Group._highs
      while occupied != 0 {
        let src = Bucket(offset: k &+ occupied.trailingZeroBitCount &>> 3)
        let hashValue = selector(src)
        // The target table has no tombstones, and it has enough capacity,
        // so this never needs to rehash.
        let dst = self._claimFreeBucket(forHashValue: hashValue)!
        finalizer(dst)
        occupied &= occupied &- 1
      }
      k &+= 8
    }
    source.clear()
  }
}
