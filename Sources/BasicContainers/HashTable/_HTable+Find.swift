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
    // Visit groups of control bytes along the probe sequence, only calling
    // `tester` on buckets whose tag matches. We can stop at the first group
    // that contains an empty bucket, as insertions never skip over such
    // groups. We also stop after `_maxProbeLength` groups, as no item is
    // further than that along its probe sequence.
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let mask = bucketCount &- 1
    let tag = Self.tag(forHashValue: hashValue)
    var start = idealBucket(forHashValue: hashValue)._offset
    var stride: UInt = 0
    var probes = 1
    while true {
      let group = unsafe Group(bytes + Int(bitPattern: start))
      var matches = group.matches(tag)
      while matches != 0 {
        let i = UInt(bitPattern: matches.trailingZeroBitCount &>> 3)
        let bucket = Bucket(offset: (start &+ i) & mask)
        if tester(bucket) { return bucket }
        matches &= matches &- 1
      }
      if group.empties != 0 || probes >= _maxProbeLength { return nil }
      stride &+= UInt(bitPattern: Self.groupWidth)
      start = (start &+ stride) & mask
      probes &+= 1
    }
  }
}

extension _HTable {
  /// Returns the number of groups that a lookup for an item with the given
  /// hash value needs to probe to reach `bucket`, or nil if lookups would
  /// stop before reaching it.
  package func probeLength(
    forHashValue hashValue: Int,
    in bucket: Bucket
  ) -> Int? {
    assert(!isSmall)
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let mask = bucketCount &- 1
    let w = UInt(bitPattern: Self.groupWidth)
    let groupCount = Int(bitPattern: bucketCount / w)
    var start = idealBucket(forHashValue: hashValue)._offset
    var stride: UInt = 0
    for probes in 1 ... groupCount {
      if (bucket._offset &- start) & mask < w { return probes }
      if unsafe Group(bytes + Int(bitPattern: start)).empties != 0 {
        return nil
      }
      stride &+= w
      start = (start &+ stride) & mask
    }
    return nil
  }

  /// Returns the number of groups that an unsuccessful lookup starting at the
  /// specified ideal bucket needs to probe.
  package func unsuccessfulProbeLength(from ideal: Bucket) -> Int {
    assert(!isSmall)
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let mask = bucketCount &- 1
    let w = UInt(bitPattern: Self.groupWidth)
    var start = ideal._offset
    var stride: UInt = 0
    var probes = 1
    while probes < _maxProbeLength {
      if unsafe Group(bytes + Int(bitPattern: start)).empties != 0 { break }
      stride &+= w
      start = (start &+ stride) & mask
      probes &+= 1
    }
    return probes
  }
}
