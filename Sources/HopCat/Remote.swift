import AppKit
import CoreAudio

/// 秋千遥控器：替你按一下键盘上的「播放/暂停」「下一首」，或调系统音量。按键发给系统，由正在放歌的软件自己响应
enum Remote {
    enum Key: Int { case play = 16, next = 17 }
    static func press(_ k: Key) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        for flag in [0xA00, 0xB00] {   // 按下、松开
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(flag)), timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: k.rawValue << 16 | flag, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
        }
        return true
    }

    /// 调系统音量，返回调完是多少。有的外接显示器不让调，返回空
    static func volume(by d: Float) -> Float? {
        var dev = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size), a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &dev) == noErr else { return nil }
        var v = AudioObjectPropertyAddress(mSelector: 0x766D_7663 /* 'vmvc'，总音量 */, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain), now = Float32(0), can = DarwinBoolean(false); n = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectIsPropertySettable(dev, &v, &can) == noErr, can.boolValue, AudioObjectGetPropertyData(dev, &v, 0, nil, &n, &now) == noErr else { return nil }
        now = min(max(now + d, 0), 1); return AudioObjectSetPropertyData(dev, &v, 0, nil, n, &now) == noErr ? now : nil
    }
}
