import Database

struct TimingTestWallClock: WallClock {
    var now: Timestamp {
        Timestamp(secondsSinceUnixEpoch: 1_700_000_000)
    }
}
