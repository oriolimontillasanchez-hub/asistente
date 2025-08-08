
import UIKit
import Speech
import AVFoundation

class ViewController: UIViewController, SFSpeechRecognizerDelegate {
    
    let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
    let audioEngine = AVAudioEngine()
    let request = SFSpeechAudioBufferRecognitionRequest()
    var recognitionTask: SFSpeechRecognitionTask?
    let synthesizer = AVSpeechSynthesizer()

    @IBOutlet weak var textView: UITextView!
    @IBOutlet weak var startButton: UIButton!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        speechRecognizer?.delegate = self
        SFSpeechRecognizer.requestAuthorization { authStatus in
            DispatchQueue.main.async {
                self.startButton.isEnabled = (authStatus == .authorized)
            }
        }
    }
    
    @IBAction func startListening(_ sender: UIButton) {
        try? startRecording()
    }
    
    func startRecording() throws {
        let node = audioEngine.inputNode
        let recordingFormat = node.outputFormat(forBus: 0)
        node.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            self.request.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()
        
        recognitionTask = speechRecognizer?.recognitionTask(with: request) { result, error in
            if let result = result {
                let spokenText = result.bestTranscription.formattedString
                self.textView.text = spokenText
                if result.isFinal {
                    self.audioEngineStop()
                    self.sendToGPT(spokenText)
                }
            }
        }
    }

    func audioEngineStop() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionTask?.cancel()
    }

    func sendToGPT(_ text: String) {
        let apiKey = "TU_API_KEY_AQUI"
        let endpoint = "https://api.openai.com/v1/chat/completions"
        let prompt = "Eres MontillaGPT. Hablas como un joven dominicano relajado. Usa frases como 'diache', 'ta to', 'oye manín'. Responde a: \(text)"
        let body: [String: Any] = [
            "model": "gpt-3.5-turbo",
            "messages": [
                ["role": "system", "content": "Habla como MontillaGPT, un pana caribeño con flow."],
                ["role": "user", "content": text]
            ]
        ]
        
        guard let url = URL(string: endpoint) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        let task = URLSession.shared.dataTask(with: request) { data, _, _ in
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]],
               let message = choices.first?["message"] as? [String: Any],
               let content = message["content"] as? String {
                DispatchQueue.main.async {
                    self.textView.text = content
                    self.speak(content)
                }
            }
        }
        task.resume()
    }

    func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "es-ES")
        synthesizer.speak(utterance)
    }
}
