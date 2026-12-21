import Foundation

@main struct VisionCheck {
  @MainActor static func main() async {
    guard let key = ProcessInfo.processInfo.environment["NVIDIA_API_KEY"], !key.isEmpty else {
      print("Set NVIDIA_API_KEY")
      exit(1)
    }
    let result = await NIM.probe(key: key, model: NIM.model)
    print(result.1)
    if !result.0 { exit(1) }
  }
}
