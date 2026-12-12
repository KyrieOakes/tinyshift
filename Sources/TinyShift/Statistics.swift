import SwiftUI
import TinyShiftCore

private func weekDate(_ offset: Int, _ now: Date = Date()) -> Date {
  Calendar.current.date(byAdding: .weekOfYear, value: offset, to: now) ?? now
}

private func dateString(_ date: Date, showYear: Bool = false) -> String {
  let cal = Calendar.current
  let year = showYear ? "\(cal.component(.year,from:date)) 年 " : ""
  return "\(year)\(cal.component(.month,from:date)) 月 \(cal.component(.day,from:date)) 日"
}

struct WeekPicker: View {
  @Binding var offset: Int
  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { context in
      let week = Week(containing: weekDate(offset, context.date), records: [])
      let a = week.days[0].id
      let b = week.days[6].id
      let otherYear = !Calendar.current.isDate(a, equalTo: context.date, toGranularity: .year)
      HStack(spacing: 8) {
        if offset != 0 {
          Button("本周") { offset = 0 }.buttonStyle(.borderless)
        }
        HStack(spacing: 7) {
          RoundAction(symbol: "chevron.left", title: "上一周", size: 34) { offset -= 1 }
          Text(
            "\(dateString(a,showYear:otherYear)) – \(dateString(b,showYear:!Calendar.current.isDate(a,equalTo:b,toGranularity:.year)))"
          )
          .font(.system(size: 14, weight: .medium, design: .rounded)).monospacedDigit()
          RoundAction(symbol: "chevron.right", title: "下一周", size: 34) { offset += 1 }
            .disabled(offset >= 0).opacity(offset >= 0 ? 0.3 : 1)
        }.padding(4).glassCapsule()
      }
    }
  }
}

struct WeekView: View {
  @EnvironmentObject var model: Model
  @State private var selected: Int?
  @State private var hovered: Int?
  let weekOffset: Int
  private var theme: Market { model.market }
  private let labels = ["一", "二", "三", "四", "五", "六", "日"]
  var body: some View {
    TimelineView(.periodic(from: .now, by: 60)) { context in
      let week = Week(containing: weekDate(weekOffset, context.date), records: model.records)
      let dayIndex =
        hovered ?? selected ?? week.days.firstIndex {
          Calendar.current.isDate($0.id, inSameDayAs: context.date)
        } ?? 6
      let day = week.days[dayIndex]
      GeometryReader { box in
        let small = box.size.height < 428
        let accent = theme.accent
        let peak = max(60.0, week.days.map(\.seconds).max() ?? 0)
        VStack(spacing: small ? 14 : 24) {
          HStack(spacing: 0) {
            metric(
              weekOffset == 0 ? "本周专注" : "全周专注", ClockCaption.compact(week.seconds), first: true)
            metric("完成轮次", "\(week.completions) 次")
            metric("学习天数", "\(week.focusedDays) 天")
            metric("完整单次平均", week.meanCompleted.map(ClockCaption.compact) ?? "—")
          }
          .padding(.horizontal, 4)
          .padding(.top, small ? 6 : 12)
          Divider()
          HStack(alignment: .center) {
            Text("每天的专注时间").font(.system(size: 17, weight: .semibold))
            Spacer()
            HStack(spacing: 6) {
              Circle().fill(accent).frame(width: 8, height: 8)
              Text("专注时长").font(.system(size: 12)).foregroundStyle(theme.muted)
            }
          }
          GeometryReader { chart in
            ZStack {
              VStack {
                ForEach(0..<4) { i in
                  if i > 0 { Spacer() }
                  Rectangle().fill(theme.ink.opacity(0.08)).frame(height: 1)
                }
              }.padding(.top, 30).padding(.bottom, 54)
              HStack(alignment: .bottom, spacing: 6) {
                ForEach(week.days.indices, id: \.self) { i in
                  let d = week.days[i]
                  let value = d.seconds
                  let future = d.id > context.date
                  let active = i == dayIndex
                  let bar = max(3, CGFloat(value / peak) * max(1, chart.size.height - 86))
                  Button {
                    selected = i
                  } label: {
                    VStack(spacing: 0) {
                      Spacer(minLength: 0)
                      if value > 0 {
                        Text(ClockCaption.compact(value)).font(
                          .system(size: 11, weight: .medium, design: .rounded)
                        )
                        .lineLimit(1).minimumScaleFactor(0.66)
                        .padding(.bottom, 5)
                      }
                      RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                          value == 0
                            ? theme.ink.opacity(0.13) : accent.opacity(active ? 0.95 : 0.53)
                        )
                        .frame(width: min(chart.size.width * 0.057, 52), height: bar)
                      Text("周" + labels[i])
                        .font(.system(size: 13, weight: active ? .semibold : .regular))
                        .padding(.top, 11)
                      Text(String(Calendar.current.component(.day, from: d.id)))
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .padding(.top, 3)
                        .padding(.bottom, 3)
                    }.foregroundStyle(active ? theme.accent : theme.muted)
                      .frame(maxWidth: .infinity, maxHeight: .infinity)
                      .background(
                        active ? theme.accent.opacity(0.075) : .clear,
                        in: RoundedRectangle(cornerRadius: 12)
                      )
                      .opacity(future ? 0.48 : 1)
                  }
                  .buttonStyle(Pressure())
                  .onHover { here in
                    if here { hovered = i } else if hovered == i { hovered = nil }
                  }
                  .accessibilityLabel(
                    "\(dateString(d.id))，\(ClockCaption.compact(value))，完成 \(d.completions) 次")
                }
              }
            }
          }
          HStack(spacing: 12) {
            Image(systemName: "calendar")
            Text(dateString(day.id)).fontWeight(.medium)
            Text("·").opacity(0.6)
            Text("专注 \(ClockCaption.compact(day.seconds))")
            Text("完成 \(day.completions) 次")
            if day.partials > 0 { Text("提前结束 \(day.partials) 次") }
            Spacer()
            if week.seconds == 0 && week.completions == 0 { Text("这周还没有学习记录") }
          }.foregroundStyle(theme.muted).font(.system(size: 13))
        }
        .padding(.vertical, small ? 20 : 27)
        .padding(.horizontal, 32)
        .frame(width: box.size.width, height: box.size.height)
        .background(theme.panel, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(
            .white.opacity(theme.night ? 0.09 : 0.95)))
      }
      .onChange(of: weekOffset) { _, _ in
        selected = nil
        hovered = nil
      }
    }
  }
  private func metric(_ name: String, _ text: String, first: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(name).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.muted)
      Text(text).font(.system(size: first ? 31 : 25, weight: .semibold, design: .rounded))
        .monospacedDigit().foregroundStyle(first ? theme.accent : theme.ink)
        .lineLimit(1).minimumScaleFactor(0.60).frame(height: 38)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
