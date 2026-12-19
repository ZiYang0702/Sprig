import {Fragment, type ReactNode} from 'react'
import type {Mark} from './marks'

export function Formatted({text, marks}: {text: string; marks?: Mark[]}) {
  if (!marks?.length) return text
  const edges = [0, text.length, ...marks.flatMap(m => [m.start, m.end])]
  const cuts = [...new Set(edges)].filter(n => n >= 0 && n <= text.length).sort((a,b) => a-b)
  return cuts.slice(1).map((end, i) => {
    const start = cuts[i]
    let part: ReactNode = text.slice(start, end)
    for (const m of marks) {
      if (m.start > start || m.end < end) continue
      if (m.style === 'bold') part = <strong>{part}</strong>
      if (m.style === 'underline') part = <u>{part}</u>
      if (m.style === 'strike') part = <s>{part}</s>
    }
    return <Fragment key={start}>{part}</Fragment>
  })
}
