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

import CollectionsBenchmark
import BasicContainers

extension Benchmark {
  public mutating func addUniqueSetBenchmarks() {
#if compiler(>=6.4)
    self.add(
      title: "UniqueSet<Int> successful contains",
      input: ([Int], [Int]).self
    ) { input, lookups in
      var builder = UniqueSet<Int>(minimumCapacity: input.count)
      for i in input {
        builder.insert(i)
      }
      // Capturing a `let` avoids dynamic exclusivity checks.
      let set = builder
      return { timer in
        for i in lookups {
          precondition(set.contains(i))
        }
      }
    }

    self.add(
      title: "UniqueSet<Int> unsuccessful contains",
      input: ([Int], [Int]).self
    ) { input, lookups in
      var builder = UniqueSet<Int>(minimumCapacity: input.count)
      for i in input {
        builder.insert(i)
      }
      // Capturing a `let` avoids dynamic exclusivity checks.
      let set = builder
      let lookups = lookups.map { $0 + input.count }
      return { timer in
        for i in lookups {
          precondition(!set.contains(i))
        }
      }
    }
#endif
  }
}
