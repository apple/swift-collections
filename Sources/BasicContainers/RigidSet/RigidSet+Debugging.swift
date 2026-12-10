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

#if compiler(>=6.4) && UnstableHashedContainers

@available(SwiftStdlib 5.0, *)
extension RigidSet where Element: ~Copyable {
  public func _describe(
    bitmap: Bool = false,
    chains: Bool = false,
    buckets: Bool = false,
  ) -> String {
    var s = unsafe _table.describe(bitmap: bitmap)
    if chains {
      s += "\n"
      s += _chainDescription
    }
    if buckets, !_isSmall, !isEmpty {
      s += "\nBuckets:"
      var it = unsafe _table.makeBucketIterator()
      var c = 0
      while let next = it.nextOccupiedRegion() {
        var b = next.lowerBound
        while b != next.upperBound {
          if c.isMultiple(of: 8) { s += "\n  " }
          let hashValue = _hashValue(at: b)
          let idealBucket = unsafe _table.idealBucket(forHashValue: hashValue)
          let s1 = String(b.offset)._lpad(5)
          let s2 = String(idealBucket.offset)._rpad(5)
          s += "\(s1)→\(s2) "
          c += 1
          b._offset += 1
        }
      }
      s += "\n"
    }
    return s
  }

  public func _dump(
    bitmap: Bool = false,
    chains: Bool = false,
    buckets: Bool = false,
  ) {
    print(self._describe(bitmap: bitmap, chains: chains, buckets: buckets))
  }
  
  /// Returns histograms of the number of groups probed by successful and
  /// unsuccessful lookups. (Small tables are counted as having a single group.)
  public func _probeLengthCounts() -> (successful: [Int], unsuccessful: [Int]) {
    var positiveLengths: [Int: Int] = [:]
    var negativeLengths: [Int: Int] = [:]
    if unsafe _table.isSmall {
      if count > 0 { positiveLengths[1] = count }
      negativeLengths[1] = 1
    } else {
      var it = unsafe self._table.makeBucketIterator()
      while let next = it.nextOccupiedRegion() {
        var b = next.lowerBound
        while b != next.upperBound {
          let hashValue = self._hashValue(at: b)
          let pl = unsafe _table.probeLength(forHashValue: hashValue, in: b)
          positiveLengths[pl ?? 0, default: 0] += 1
          unsafe _table.formBucket(after: &b)
        }
      }
      var b = unsafe _table.startBucket
      let end = unsafe _table.endBucket
      while b != end {
        let nl = unsafe _table.unsuccessfulProbeLength(from: b)
        negativeLengths[nl, default: 0] += 1
        unsafe _table.formBucket(after: &b)
      }
    }
    var successful = Array(repeating: 0, count: positiveLengths.keys.max() ?? 0)
    assert(positiveLengths[0] == nil)
    var totalChainLength = 0
    var totalCount = 0
    for (length, count) in positiveLengths {
      successful[length - 1] = count
      totalChainLength += length * count
      totalCount += count
    }
    //assert(totalCount == self.count)

    var unsuccessful = Array(
      repeating: 0,
      count: 1 + (negativeLengths.keys.max() ?? 0))
    for (length, count) in negativeLengths {
      unsuccessful[length] = count
    }
    return (successful, unsuccessful)
  }
  
  package var _chainDescription: String {
    let data = self._probeLengthCounts()
    var str = ""
    do {
      str += "\nProbe length distribution in groups (for successful lookups):\n"
      let max = data.successful.max() ?? 1
      var sum = 0
      var histogram = ""
      for length in data.successful.indices {
        let count = data.successful[length]
        histogram += "\(String(length + 1)._lpad(6)): "
        let dotCount = count == 0 ? 0 : (75 * count + max) / max
        histogram += "\(String(count)._rpad(5)) "
        histogram += String(repeating: "*", count: dotCount)
        histogram += "\n"
        sum += (length + 1) * count
      }
      if unsafe _table.count > 0 {
        let avg = unsafe Double((sum * 1000 + 500) / _table.count) / 1000.0
        str += "   AVG: \(avg)\n"
      }
      str += histogram
    }
    do {
      str += "\nProbe length distribution in groups (for unsuccessful lookups):\n"
      let max = data.unsuccessful.max() ?? 1
      var sum = 0
      var histogram = ""
      for length in data.unsuccessful.indices {
        let count = data.unsuccessful[length]
        histogram += "\(String(length)._lpad(6)): "
        let dotCount = count == 0 ? 0 : (75 * count + max) / max
        histogram += "\(String(count)._rpad(5)) "
        histogram += String(repeating: "*", count: dotCount)
        histogram += "\n"
        sum += length * count
      }
      if unsafe _table.storageCapacity > 0 {
        let avg = unsafe Double((sum * 1000 + 500) / _table.storageCapacity) / 1000.0
        str += "   AVG: \(avg)\n"
      }
      str += histogram
    }
    return str
  }

  public func _checkInvariants() -> Bool {
    var passed = true
    _checkInvariants { message in
      if passed {
        passed = false
        _dump(bitmap: true, buckets: true)
      }
      print(message)
    }
    return passed
  }

  public func _checkInvariants(
    failureHandler: (String) -> Void
  ) {
    unsafe _table.checkInvariants(
      failureHandler: failureHandler,
      hashGenerator: { _hashValue(at: $0) })
  }
}

#endif
