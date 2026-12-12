import Foundation
import TinyShiftCore

public enum SoundLibrary {
  public static func url(for sound: BakerySound) -> URL? {
    let folder = "Sound"
    let file = sound.rawValue
    let ext = sound.fileExtension
    return Bundle.main.url(forResource: file, withExtension: ext, subdirectory: folder)
      ?? Bundle.module.url(forResource: file, withExtension: ext, subdirectory: folder)
  }
}
