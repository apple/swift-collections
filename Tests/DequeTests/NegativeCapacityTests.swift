import DequeModule
import Testing

@Suite struct NegativeCapacityTests {
    @Test func test_init_minimumCapacity_negative() {
        let d = Deque<Int>(minimumCapacity: -1)
        #expect(d.isEmpty)
    }
}
