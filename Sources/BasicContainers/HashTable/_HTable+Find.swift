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
#if COLLECTIONS_NO_ROBIN_HOOD_HASHING
    // Naive find
    let start = idealBucket(forHashValue: hashValue)
    var it = makeBucketIterator(from: start)
    while it.isOccupied {
      if tester(it.currentBucket) {
        return it.currentBucket
      }
      it.wrapToNextBit()
    }
    return nil
#else
    // Note: This deliberately avoids `BucketIterator`; a simple loop that
    // reloads the bitmap word on every probe generates much tighter code.
    let bitmap = self.bitmap
    let mask = bucketCount &- 1
    var bucket = idealBucket(forHashValue: hashValue)
    var remaining = _maxProbeLength
    while bitmap.isOccupied(bucket) {
      if tester(bucket) { return bucket }
      if remaining == 0 { break }
      remaining &-= 1
      bucket._offset = (bucket._offset &+ 1) & mask
    }
    return nil
#endif
  }
}
