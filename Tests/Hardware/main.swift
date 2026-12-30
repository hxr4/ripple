import AppKit
import CryptoKit
import LocalAuthentication

// Use a throwaway slot. Never read the user's clipboard, Keychain item or pin file.
let clip = Clip(id: "fixture", title: "hardware test", origin: "Test")
let slot = try PermanentPins.Slot(clip, number: 1)
let context = LAContext()
context.interactionNotAllowed = true
do {
  _ = try slot.unlock(using: context)
  fatalError("Unexpected unauthenticated decryption")
} catch let error as NSError {
  precondition(error.domain == LAError.errorDomain && error.code == LAError.notInteractive.rawValue)
}
print("Secure Enclave denied access without interaction")

// Exercise the production device key without touching users' existing pins.
let deviceIndex = try PermanentPins.DeviceIndex()
let first = try deviceIndex.comparisonKey()
let encoded = try PropertyListEncoder().encode(deviceIndex)
let restoredIndex = try PropertyListDecoder().decode(PermanentPins.DeviceIndex.self, from: encoded)
let second = try restoredIndex.comparisonKey()
precondition(first == second)
print("Device comparison key reopened without biometric access to the pin payload")
