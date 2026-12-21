import Foundation

@main struct ArchiveTests {
  @MainActor static func main() throws {
    let source = Assistant()
    source.work = [
      WorkItem(goal: "Résumé one", state: .active), WorkItem(goal: "Two", state: .queued),
      WorkItem(goal: "Done", state: .done),
    ]
    source.history = ["click"]
    let data = try source.archiveTasks()
    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    precondition(Set(json.keys) == Set(["version", "items"]))
    let target = Assistant()
    target.goal = "Unqueued draft"
    try target.restoreTasks(data)
    precondition(target.work.map(\.goal) == ["Résumé one", "Two", "Done"])
    precondition(target.work.map(\.state) == [.queued, .queued, .done])
    precondition(target.goal == "Unqueued draft" && target.history.isEmpty && target.preview == nil)
    do {
      try target.restoreTasks(data)
      fatalError("replaced nonempty list")
    } catch {}
    precondition(target.work.count == 3)
    let locked = Assistant()
    locked.busy = true
    do {
      try locked.restoreTasks(data)
      fatalError("restored while locked")
    } catch {}
    precondition(locked.work.isEmpty)
    func reject(_ bytes: Data) {
      let a = Assistant()
      a.goal = "draft"
      do {
        try a.restoreTasks(bytes)
        fatalError("accepted invalid archive")
      } catch {}
      precondition(a.work.isEmpty && a.goal == "draft")
    }
    let encoder = JSONEncoder()
    reject(Data("not json".utf8))
    reject(try encoder.encode(TaskArchive(version: 2, items: [])))
    reject(
      try encoder.encode(
        TaskArchive(
          version: 1, items: Array(repeating: ArchivedWork(goal: "x", state: .queued), count: 21))))
    reject(
      try encoder.encode(TaskArchive(version: 1, items: [ArchivedWork(goal: "  ", state: .queued)]))
    )
    reject(
      try encoder.encode(
        TaskArchive(
          version: 1,
          items: [ArchivedWork(goal: String(repeating: "x", count: 10001), state: .queued)])))
    reject(
      try JSONSerialization.data(withJSONObject: [
        "version": 1, "items": [["goal": "x", "state": "other"]],
      ]))
    reject(Data(repeating: 65, count: 250001))
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    var padded = data
    padded.append(Data(repeating: 32, count: 250_000 - data.count))
    try padded.write(to: file)
    let restored = Assistant()
    try restored.restoreTasks(TaskArchive.read(from: file))
    precondition(restored.work.count == 3)
    padded.append(32)
    try padded.write(to: file)
    do {
      _ = try TaskArchive.read(from: file)
      fatalError("read oversized file")
    } catch ArchiveError.invalid {}
    let queue = Assistant()
    queue.goal = String(repeating: "é", count: 5001)
    queue.queueGoal()
    precondition(queue.work.isEmpty)
    queue.goal = String(repeating: "é", count: 5000)
    queue.queueGoal()
    precondition(queue.work.count == 1)
    source.work = [WorkItem(goal: "", state: .queued)]
    do {
      _ = try source.archiveTasks()
      fatalError("saved blank goal")
    } catch {}
    print("Archive tests passed: round trip, safe queued restore and invalid input guards")
  }
}
