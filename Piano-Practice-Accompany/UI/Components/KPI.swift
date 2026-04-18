import SwiftUI

/// Single-value KPI tile (§2.7). Label + large mono value + optional unit.
struct KPI: View {
    let label: String
    let value: String
    let unit: String?

    init(_ label: String, value: String, unit: String? = nil) {
        self.label = label
        self.value = value
        self.unit = unit
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .ppSectionLabel()
                .lineLimit(1)
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(PPFont.numMD)
                    .foregroundStyle(Color.ppInk)
                if let unit {
                    Text(unit)
                        .font(PPFont.ui(12))
                        .foregroundStyle(Color.ppTert)
                }
            }
        }
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ppPaper2)
        .overlay(
            RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous)
                .strokeBorder(Color.ppLine, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: PPRadius.md, style: .continuous))
    }
}
