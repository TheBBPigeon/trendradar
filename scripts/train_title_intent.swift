import Foundation
import CreateML

let args = CommandLine.arguments
guard args.count >= 3 else {
    fputs("usage: swift train_title_intent.swift <training.json> <TitleIntent.mlmodel>\n", stderr)
    exit(2)
}
let inputURL = URL(fileURLWithPath: args[1])
let outputURL = URL(fileURLWithPath: args[2])

struct Row: Decodable {
    let text: String
    let label: String
}

let rows = try JSONDecoder().decode([Row].self, from: Data(contentsOf: inputURL))
var grouped: [String: [String]] = [:]
for row in rows { grouped[row.label, default: []].append(row.text) }

// Deterministic generator so the holdout split is reproducible.
struct LCG: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

var training: [String: [String]] = [:]
var testing: [String: [String]] = [:]
var rng = LCG(state: 20261227)
for (label, texts) in grouped {
    let shuffled = texts.shuffled(using: &rng)
    let holdoutCount = max(1, Int((Double(shuffled.count) * 0.2).rounded()))
    testing[label] = Array(shuffled.prefix(holdoutCount))
    training[label] = Array(shuffled.dropFirst(holdoutCount))
}

let trainingCount = training.values.reduce(0) { $0 + $1.count }
let testingCount = testing.values.reduce(0) { $0 + $1.count }
print("training rows: \(trainingCount), holdout rows: \(testingCount)")

let classifier = try MLTextClassifier(trainingData: training)
let metrics = classifier.evaluation(on: testing)
print("holdout classificationAccuracy: \(1.0 - metrics.classificationError)")
print("holdout classificationError: \(metrics.classificationError)")

let metadata = MLModelMetadata(
    author: "TopicRadar",
    shortDescription: "Six-class Bilibili title intent classifier. Bootstrap labels from rule patterns; bundled in the MVP and not remotely updated.",
    license: "MIT",
    version: "1"
)
try classifier.write(to: outputURL, metadata: metadata)
print("wrote \(outputURL.path)")

func f1(predicted: String, expected: String, label: String) -> Double {
    return (predicted == label && expected == label) ? 1 : 0
}

var perLabel: [String: (tp: Int, fp: Int, fn: Int)] = [:]
for label in grouped.keys { perLabel[label] = (0, 0, 0) }
for label in grouped.keys {
    for text in testing[label] ?? [] {
        let predicted = try classifier.prediction(from: text)
        for actual in grouped.keys {
            let tp = (actual == label && predicted == actual) ? 1 : 0
            let fp = (actual != label && predicted == actual) ? 1 : 0
            let fn = (actual == label && predicted != actual) ? 1 : 0
            var counts = perLabel[actual]!
            counts.tp += tp
            counts.fp += fp
            counts.fn += fn
            perLabel[actual] = counts
        }
    }
}
for (label, c) in perLabel.sorted(by: { $0.key < $1.key }) {
    let precision = c.tp + c.fp > 0 ? Double(c.tp) / Double(c.tp + c.fp) : 0
    let recall = c.tp + c.fn > 0 ? Double(c.tp) / Double(c.tp + c.fn) : 0
    let f1 = precision + recall > 0 ? 2 * precision * recall / (precision + recall) : 0
    print(String(format: "%@: precision %.3f recall %.3f f1 %.3f", label, precision, recall, f1))
}
