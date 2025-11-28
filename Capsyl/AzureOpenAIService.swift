
import Foundation
import Combine

struct AzureMedicationInfo {
    let isMedicine: Bool
    let confidence: Double
    let expiryDate: String?
    let lotNumber: String?
    let ndcNumber: String?
    let storageInstructions: String?
    let warnings: String?
    let extractedText: String?
    let consequencesWhenExpired: String?
}

class AzureOpenAIService: ObservableObject {
    @Published var isProcessing = false
    @Published var extractedInfo: AzureMedicationInfo?
    @Published var errorMessage: String?

    private let endpoint: String
    private let apiKey: String
    private let deployment: String
    private let apiVersion: String

    init() {

        self.endpoint = (ProcessInfo.processInfo.environment["AZURE_OPENAI_ENDPOINT"] ??
                       Bundle.main.object(forInfoDictionaryKey: "AZURE_OPENAI_ENDPOINT") as? String ??
                       Bundle.main.object(forInfoDictionaryKey: "INFOPLIST_KEY_AZURE_OPENAI_ENDPOINT") as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        self.apiKey = (ProcessInfo.processInfo.environment["AZURE_OPENAI_API_KEY"] ??
                     Bundle.main.object(forInfoDictionaryKey: "AZURE_OPENAI_API_KEY") as? String ??
                     Bundle.main.object(forInfoDictionaryKey: "INFOPLIST_KEY_AZURE_OPENAI_API_KEY") as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        self.deployment = (ProcessInfo.processInfo.environment["AZURE_OPENAI_DEPLOYMENT"] ??
                         Bundle.main.object(forInfoDictionaryKey: "AZURE_OPENAI_DEPLOYMENT") as? String ??
                         Bundle.main.object(forInfoDictionaryKey: "INFOPLIST_KEY_AZURE_OPENAI_DEPLOYMENT") as? String ?? "gpt-4o").trimmingCharacters(in: .whitespacesAndNewlines)

        self.apiVersion = (ProcessInfo.processInfo.environment["AZURE_OPENAI_API_VERSION"] ??
                         Bundle.main.object(forInfoDictionaryKey: "AZURE_OPENAI_API_VERSION") as? String ??
                         Bundle.main.object(forInfoDictionaryKey: "INFOPLIST_KEY_AZURE_OPENAI_API_VERSION") as? String ?? "2024-04-01-preview").trimmingCharacters(in: .whitespacesAndNewlines)

    }

    func analyzeMedicationByName(medicationName: String) async -> AzureMedicationInfo? {
        await MainActor.run {
            isProcessing = true
            errorMessage = nil
        }

        if errorMessage?.contains("not configured") == true {
            await MainActor.run {
                errorMessage = "Azure OpenAI not configured. Please set up Azure OpenAI credentials to analyze medications."
                isProcessing = false
            }
            return nil
        }

        do {
            let result = try await callAzureOpenAIByName(medicationName: medicationName)

            await MainActor.run {
                self.extractedInfo = result
                self.isProcessing = false
            }

            return result

        } catch {
            await MainActor.run {
                errorMessage = "Failed to analyze medication: \(error.localizedDescription)"
                isProcessing = false
            }
            return nil
        }
    }

    private func callAzureOpenAIByName(medicationName: String) async throws -> AzureMedicationInfo {
        guard let url = URL(string: "\(endpoint)/openai/deployments/\(deployment)/chat/completions?api-version=\(apiVersion)") else {
            throw AzureOpenAIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("\(apiKey)", forHTTPHeaderField: "api-key")

        let requestBody = AzureOpenAIRequest(
            messages: [
                AzureOpenAIMessage(
                    role: "user",
                    content: [
                        AzureOpenAIContent(
                            type: "text",
                            text:"""
                            Analyze the medication: "\(medicationName)"
                            
                            Provide information about this medication and respond with a JSON object containing:
                            - isMedicine: boolean (true if this is a known medication)
                            - confidence: number (0.0 to 1.0)
                            - storageInstructions: string (how to store this medication properly)
                            - consequencesWhenExpired: string (specific health risks and consequences of taking this medication when expired)
                            
                            For storageInstructions, provide specific information about:
                            - Temperature requirements (room temperature, refrigerated, etc.)
                            - Environment conditions (away from moisture, light, heat)
                            - Container requirements (original packaging, airtight containers)
                            
                            For consequencesWhenExpired, provide specific information about what happens when this medication expires, including:
                            - Loss of effectiveness
                            - Potential health risks
                            - Chemical breakdown effects
                            - Safety concerns
                            
                            For warnings, provide important safety information including:
                            - Dosage limits
                            - Drug interactions
                            - Side effects
                            - Contraindications
                            
                            Only respond with valid JSON, no markdown formatting.
                            """,
                            imageUrl: nil
                        )
                    ]
                )
            ],
            maxTokens: 1000,
            temperature: 0.1
        )

        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        request.httpBody = try encoder.encode(requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AzureOpenAIError.invalidResponse
        }

        if httpResponse.statusCode != 200 {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw AzureOpenAIError.serverError(httpResponse.statusCode, errorMessage)
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let apiResponse = try decoder.decode(AzureOpenAIResponse.self, from: data)

        guard let content = apiResponse.choices.first?.message.content else {
            throw AzureOpenAIError.invalidJSON
        }

        var cleanedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanedContent.hasPrefix("```json") {
            cleanedContent = cleanedContent.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        } else if cleanedContent.hasPrefix("```") {
            cleanedContent = cleanedContent.replacingOccurrences(of: "```", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let jsonData = cleanedContent.data(using: .utf8),
              let jsonObject = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw AzureOpenAIError.invalidJSON
        }

        let isMedicine = jsonObject["isMedicine"] as? Bool ?? false
        let confidence = jsonObject["confidence"] as? Double ?? 0.0
        let expiryDate = jsonObject["expiryDate"] as? String
        let lotNumber = jsonObject["lotNumber"] as? String
        let ndcNumber = jsonObject["ndcNumber"] as? String
        let storageInstructions = jsonObject["storageInstructions"] as? String
        let warnings = jsonObject["warnings"] as? String
        let extractedText = jsonObject["extractedText"] as? String
        let consequencesWhenExpired = jsonObject["consequencesWhenExpired"] as? String

        return AzureMedicationInfo(
            isMedicine: isMedicine,
            confidence: confidence,
            expiryDate: expiryDate,
            lotNumber: lotNumber,
            ndcNumber: ndcNumber,
            storageInstructions: storageInstructions,
            warnings: warnings,
            extractedText: extractedText,
            consequencesWhenExpired: consequencesWhenExpired
        )
    }

}

struct AzureOpenAIRequest: Codable {
    let messages: [AzureOpenAIMessage]
    let maxTokens: Int
    let temperature: Double

    enum CodingKeys: String, CodingKey {
        case messages
        case maxTokens = "max_tokens"
        case temperature
    }
}

struct AzureOpenAIMessage: Codable {
    let role: String
    let content: [AzureOpenAIContent]
}

struct AzureOpenAIContent: Codable {
    let type: String
    let text: String?
    let imageUrl: AzureOpenAIImageURL?

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case imageUrl = "image_url"
    }
}

struct AzureOpenAIImageURL: Codable {
    let url: String
}

struct AzureOpenAIResponse: Codable {
    let choices: [AzureOpenAIChoice]
}

struct AzureOpenAIChoice: Codable {
    let message: AzureOpenAIMessageResponse
}

struct AzureOpenAIMessageResponse: Codable {
    let content: String?
}

enum AzureOpenAIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case invalidJSON
    case serverError(Int, String)
    case noContent

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid Azure OpenAI URL"
        case .invalidResponse:
            return "Invalid Azure OpenAI response"
        case .invalidJSON:
            return "Invalid JSON response from Azure OpenAI"
        case .serverError(let code, let message):
            return "Azure OpenAI error \(code): \(message)"
        case .noContent:
            return "No content in Azure OpenAI response"
        }
    }
}
