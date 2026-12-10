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

#if !COLLECTIONS_SINGLE_MODULE
import InternalCollectionsUtilities
#endif

extension _HTable {
  @inlinable
  internal func find_Small(
    tester: (Bucket) -> Bool,
  ) -> Bucket? {
    assert(isSmall)
    // Linear search
    var bucket = Bucket(offset: 0)
    while bucket.offset < count {
      if tester(bucket) { return bucket }
      bucket._offset &+= 1
    }
    return nil
  }

  @inlinable
  internal func find_Large(
    hashValue: Int,
    tester: (Bucket) -> Bool,
  ) -> Bucket? {
    assert(!isSmall)
    // Scan the collision chain one group of control bytes at a time, only
    // calling `tester` on buckets whose tag matches. Collision chains are
    // contiguous, so we can stop at the first empty bucket. We also stop
    // after `_maxProbeLength` buckets, as no item can be further than that
    // from its ideal bucket.
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let mask = bucketCount &- 1
    let tag = Self.tag(forHashValue: hashValue)
    var start = idealBucket(forHashValue: hashValue)._offset
    var remaining = _maxProbeLength
    while true {
      let group = unsafe Group(bytes + Int(bitPattern: start))
      var matches = group.matches(tag)
      let empties = group.empties
      if empties != 0 {
        // Ignore everything at or after the first empty bucket.
        matches &= (empties & (0 &- empties)) &- 1
      }
      while matches != 0 {
        let i = UInt(bitPattern: matches.trailingZeroBitCount &>> 3)
        let bucket = Bucket(offset: (start &+ i) & mask)
        if tester(bucket) { return bucket }
        matches &= matches &- 1
      }
      if empties != 0 || remaining <= Self.groupWidth { return nil }
      remaining &-= Self.groupWidth
      start = (start &+ UInt(bitPattern: Self.groupWidth)) & mask
    }
  }
}
