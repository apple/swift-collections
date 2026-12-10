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
  package func maxOccupiedRun() -> Int {
    if isSmall { return self.count }
    var maxOccupiedRun = 0
    var it = self.makeBucketIterator()
    var first = true
    var wrap = 0
    while let next = it.nextOccupiedRegion() {
      if first, next.lowerBound.offset == 0 {
        wrap = next._offsets.count
      }
      first = false
      var c = next._offsets.count
      if next.upperBound == self.endBucket {
        c += wrap
      }
      maxOccupiedRun = max(maxOccupiedRun, c)
    }
    return maxOccupiedRun
  }

  package var _bitmapDescription: String {
    let multiline = self.endBucket.offset > Word.capacity
    var str = ""
    if !self.isSmall {
      let lastWord = self.endBucket.bit > 0 ? self.endBucket.word : self.endBucket.word - 1
      var it = self.makeBucketIterator()
      while !it.isAtEnd {
        if it.currentBucket.isOnWordBoundary {
          if multiline {
            str += "\n  "
            str += it.currentBucket.word == lastWord ? "└╴" : "├╴"
            str += "[" + String(it.currentBucket.offset)._lpad(8, with: "0") + "] "
          } else {
            str += " "
          }
        } else if it.currentBucket.bit % 8 == 0 {
          str += "∙"
        }
        str.append(it.isOccupied ? "■" : "□")
        it.advanceToNextBit()
      }
    }
    return str
  }

  package func describe(
    bitmap: Bool = false,
  ) -> String {
    let bitmapDesc = bitmap ? self._bitmapDescription : ""
    let multiline = bitmapDesc.unicodeScalars.contains("\n")
    var s = "⌗ \(scale == 0 ? "small" : "large@\(scale)")"
    s += "\(multiline ? "" : bitmapDesc) "
    s += "\(count)/\(capacity)/\(bucketCount), "
    s += "maxProbeLength: \(_maxProbeLength), "
    s += "tombstones: \(_tombstoneCount), "
    s += "maxOccupiedRun: \(maxOccupiedRun())"

    if !self.isSmall, multiline {
      s += bitmapDesc
    }
    return s
  }

  package var description: String {
    describe()
  }

  package func checkInvariants(
    failureHandler: (String) -> Void,
    hashGenerator: (Bucket) -> Int
  ) {
#if DEBUG
    if self.count > self.capacity {
      failureHandler("Count exceeds capacity (count: \(count), capacity: \(capacity))")
    }
    if self.capacity > self.storageCapacity {
      failureHandler("Capacity exceeds storage capacity (capacity: \(capacity), storage: \(self.storageCapacity))")
    }
    if isSmall {
      if self.capacity > _HTable.maximumUnhashedCount {
        failureHandler("Oversized small table (capacity: \(self.capacity)")
      }
      if _maxProbeLength != self.count {
        failureHandler(
          "Invalid max probe length for small table (count: \(self.count), mpl: \(self._maxProbeLength)")
      }
      return
    }

    // large
    for i in 0 ..< Self.groupWidth {
      let b = unsafe _controlBytes.unsafelyUnwrapped[i]
      let m = unsafe _controlBytes.unsafelyUnwrapped[self.storageCapacity + i]
      if b != m {
        failureHandler("Mismatching mirrored control byte (bucket: \(i), byte: \(b), mirror: \(m))")
      }
    }
    var occupiedCount = 0
    var deletedCount = 0
    for i in 0 ..< self.storageCapacity {
      let byte = unsafe _controlBytes.unsafelyUnwrapped[i]
      if byte & 0x80 != 0 {
        occupiedCount += 1
      } else if byte == Self.deletedControlByte {
        deletedCount += 1
      } else if byte != Self.emptyControlByte {
        failureHandler("Invalid control byte (bucket: \(i), byte: \(byte))")
      }
    }
    if occupiedCount != self.count {
      failureHandler("Count does not match number of occupied buckets (count: \(self.count), occupied: \(occupiedCount))")
    }
    if deletedCount != _tombstoneCount {
      failureHandler("Tombstone count does not match number of deleted buckets (stored: \(_tombstoneCount), actual: \(deletedCount))")
    }
    if occupiedCount + deletedCount > _maxUsedBucketCount {
      failureHandler("Too many used buckets (occupied: \(occupiedCount), deleted: \(deletedCount), limit: \(_maxUsedBucketCount))")
    }

    var maxProbeLength = 0
    var it = self.makeBucketIterator()
    while let region = it.nextOccupiedRegion() {
      var bucket = region.lowerBound
      while bucket < region.upperBound {
        let hash = hashGenerator(bucket)
        let tag = bitmap.controlByte(at: bucket)
        if tag != Self.tag(forHashValue: hash) {
          failureHandler("Mismatching control byte (bucket: \(bucket), tag: \(tag), expected: \(Self.tag(forHashValue: hash)))")
        }
        if let pl = self.probeLength(forHashValue: hash, in: bucket) {
          if pl > _maxProbeLength {
            failureHandler("Unreachable item: probe length exceeds max (bucket: \(bucket), probeLength: \(pl), maxProbeLength: \(_maxProbeLength))")
          }
          maxProbeLength = Swift.max(pl, maxProbeLength)
        } else {
          failureHandler("Unreachable item: lookups stop before reaching it (bucket: \(bucket))")
        }
        bucket._offset += 1
      }
    }
    if maxProbeLength > _maxProbeLength {
      // Note: the actual mpl can be lower than the stored one, due to removals.
      failureHandler(
        "Bad maximum probe length (stored: \(_maxProbeLength), actual: \(maxProbeLength))")
    }
#endif
  }
}
