import Foundation
import TinyShiftCore

public enum SoundLibrary {
  // macOS resolves a named notification sound in the main application bundle.
  // SwiftPM command-line builds keep the same WAV in the module's Sound folder.
  public static let completionFile = "Completion.wav"
  public static var completionURL: URL? {
    Bundle.main.url(forResource: completionFile, withExtension: nil)
      ?? Bundle.module.url(forResource: completionFile, withExtension: nil, subdirectory: "Sound")
  }

  public static func url(for sound: BakerySound) -> URL? {
    let folder = "Sound"
    let file = sound.rawValue
    let ext = sound.fileExtension
    return Bundle.main.url(forResource: file, withExtension: ext, subdirectory: folder)
      ?? Bundle.module.url(forResource: file, withExtension: ext, subdirectory: folder)
  }
}
