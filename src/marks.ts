export type Mark = { start: number; end: number; style: 'bold' | 'underline' | 'strike' }

function compact(marks: Mark[]) {
  const result: Mark[] = []
  const last = new Map<Mark['style'], Mark>()
  for (const mark of marks.sort((a,b) => a.start - b.start || a.end - b.end)) {
    if (mark.start >= mark.end) continue
    const previous = last.get(mark.style)
    if (previous && previous.end >= mark.start) previous.end = Math.max(previous.end, mark.end)
    else {
      const copy = {...mark}
      result.push(copy)
      last.set(mark.style, copy)
    }
  }
  return result
}

export function covers(marks: Mark[], range: Mark) {
  return marks.some(m => m.style === range.style && m.start <= range.start && m.end >= range.end)
}

export function toggleMark(marks: Mark[], range: Mark) {
  if (!covers(marks, range)) return compact([...marks, range])
  return compact(marks.flatMap(m => m.style !== range.style ? [m] : [
    {...m, end: Math.min(m.end, range.start)},
    {...m, start: Math.max(m.start, range.end)}
  ]))
}

export function moveMarks(marks: Mark[], before: string, after: string, caret: number) {
  if (!marks.length || before === after) return marks
  let start = 0
  let oldEnd = before.length
  let newEnd = after.length
  while (start < caret && start < oldEnd && before[start] === after[start]) start++
  while (oldEnd > start && newEnd > start && before[oldEnd-1] === after[newEnd-1]) {
    oldEnd--
    newEnd--
  }
  const delta = newEnd - oldEnd
  return compact(marks.map(m => {
    if (m.end <= start) return m
    if (m.start >= oldEnd) return {...m, start: m.start + delta, end: m.end + delta}
    return {...m, start: Math.min(start, m.start), end: Math.max(m.end + delta, newEnd)}
  }))
}

export function trimMarks(text: string, marks?: Mark[]) {
  if (!marks?.length) return undefined
  const offset = text.length - text.trimStart().length
  const length = text.trim().length
  return compact(marks.map(m => ({
    ...m, start: Math.max(0, m.start - offset), end: Math.min(length, m.end - offset)
  })))
}
