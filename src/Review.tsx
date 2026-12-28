import {useLayoutEffect, useMemo, useRef, useState} from 'react'
import {flushSync} from 'react-dom'
import * as stylex from '@stylexjs/stylex'
import {Check, Copy, X} from 'lucide-react'
import type {Board} from './model'
import {reviewData, reviewText, type Period} from './reviewData'
import {s} from './styles'

const common = new Map([
  ['Asia/Shanghai','上海'], ['Asia/Hong_Kong','香港'], ['Asia/Taipei','台北'],
  ['Asia/Tokyo','东京'], ['Asia/Singapore','新加坡'], ['Europe/London','伦敦'],
  ['America/New_York','纽约'], ['America/Los_Angeles','洛杉矶'], ['UTC','协调世界时']
])
const others = (Intl.supportedValuesOf?.('timeZone') ?? []).filter(zone => !common.has(zone))

type Props = {
  board: Board
  today: string
  busy: boolean
  error: string
  close: () => void
  setZone: (zone: string) => void
}

export function Review({board, today, busy, error, close, setZone}: Props) {
  const dialog = useRef<HTMLDialogElement>(null)
  const [period, setPeriod] = useState<Period>('今日')
  const [copyState, setCopyState] = useState<'ready' | 'copied' | 'manual'>('ready')
  const field = useRef<HTMLTextAreaElement>(null)
  const data = useMemo(() => reviewData(board.projects, today, period), [board.projects, today, period])
  const text = useMemo(() => reviewText(data), [data])
  const zone = board.timeZone
  const system = Intl.DateTimeFormat().resolvedOptions().timeZone

  useLayoutEffect(() => { dialog.current?.showModal() }, [])
  useLayoutEffect(() => { setCopyState('ready') }, [period, today, zone])

  async function copy() {
    try {
      await navigator.clipboard.writeText(text)
      setCopyState('copied')
    } catch {
      // On local WKWebView pages select inside the modal so ⌘C also works if both APIs fail.
      flushSync(() => setCopyState('manual'))
      const node = field.current
      if (!node || node.value !== text) return
      node.focus()
      node.select()
      try {
        if (document.execCommand('copy')) setCopyState('copied')
      } catch { /* Keep the selection available for manual copy. */ }
    }
  }

  return <dialog ref={dialog} aria-label="回顾" {...stylex.props(r.dialog)}
    onCancel={ev => {ev.preventDefault(); if (!busy) close()}}>
    <div {...stylex.props(s.form, r.frame)}>
      <div {...stylex.props(s.row)}>
        <h2 {...stylex.props(s.heading, s.space)}>回顾</h2>
        {(['今日', '本周'] as const).map(item =>
          <button key={item} aria-label={item} aria-pressed={period === item} onClick={() => setPeriod(item)}
            {...stylex.props(r.tab, period === item && s.selected)}>{item}</button>)}
        <button aria-label="关闭回顾" disabled={busy} onClick={close} {...stylex.props(s.icon)}><X size={16}/></button>
      </div>
      <p {...stylex.props(r.caption)}>{data.dates}</p>
      {copyState === 'manual' ? <>
        <p role="status">自动复制失败，请按 ⌘C 复制。</p>
        <textarea ref={field} readOnly aria-label="回顾文本" value={text} {...stylex.props(r.manual)}/>
      </> : <div key={period + today} {...stylex.props(r.results)}>
        {data.groups.map(group => <section key={group.id} {...stylex.props(r.project)}>
          <h2 {...stylex.props(r.title)}>{group.name}</h2>
          {group.sections.map(({label, tasks}) => <div key={label} {...stylex.props(r.section)}>
            <span {...stylex.props(r.caption)}>{label} · {tasks.length}</span>
            <div>{tasks.map(task => <p key={task.id}>{task.title}</p>)}</div>
          </div>)}
        </section>)}
        {!data.groups.length && <p {...stylex.props(s.empty, r.caption)}>暂无可回顾的事项</p>}
      </div>}
      {error && <div role="alert" {...stylex.props(s.warning)}>{error}</div>}
      <div {...stylex.props(s.row, s.actions)}>
        <label {...stylex.props(s.row, r.caption, r.zone)}>工作时区
          <select aria-label="工作时区" value={zone ?? ''} disabled={busy} {...stylex.props(r.select)}
            title={zone ?? system} onChange={ev => setZone(ev.target.value)}>
            <option value="">跟随系统 · {system}</option>
            {[...common].map(([id, name]) => <option key={id} value={id}>{name} · {id}</option>)}
            {zone && !common.has(zone) && !others.includes(zone) && <option>{zone}</option>}
            <optgroup label="其他时区">{others.map(id => <option key={id}>{id}</option>)}</optgroup>
          </select>
        </label>
        <button aria-label="复制回顾" disabled={busy || !data.groups.length} {...stylex.props(s.primary)} onClick={copy}>
          {copyState === 'copied' ? <><Check size={14}/>已复制</> : <><Copy size={14}/>复制回顾</>}
        </button>
      </div>
    </div>
  </dialog>
}

const r = stylex.create({
  dialog: {width:'min(520px, 92vw)'},
  frame: {height:'min(540px, calc(100vh - 32px))'},
  tab: {height:30, padding:'0 12px', fontSize:13, fontWeight:550, borderRadius:15, color:'var(--secondary)'},
  caption: {fontSize:12, color:'var(--secondary)'},
  results: {minHeight:0, flexGrow:1, overflowY:'auto', overflowWrap:'anywhere'},
  project: {backgroundColor:'white', padding:'12px 15px', borderRadius:14, marginBottom:8},
  title: {fontSize:15, fontWeight:620},
  section: {display:'grid', gridTemplateColumns:'88px 1fr', marginTop:7, lineHeight:'22px'},
  zone: {minWidth:0, whiteSpace:'nowrap', flexGrow:1},
  select: {fontSize:12, minWidth:0, flexGrow:1, textOverflow:'ellipsis'},
  manual: {minHeight:0, flexGrow:1}
})
