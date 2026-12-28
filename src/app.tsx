import {useEffect, useLayoutEffect, useRef, useState, useCallback} from 'react'
import {createRoot} from 'react-dom/client'
import {flushSync} from 'react-dom'
import {dayKey} from './calendar'
import {Minus, Pin, Plus, Check, Columns2, Rows2, CalendarRange} from 'lucide-react'
import * as stylex from '@stylexjs/stylex'
import {beginDrag} from './drag'
import {reorder, toggleTask} from './reorder'
import {Column} from './Column'
import {EditDialog} from './Editor'
import {Review} from './Review'
import {s} from './styles'
import {send, update, type Settings, type Editor, type Board, type Project, type Task, type Flag} from './model'

function BoardView({board:initial, pinned:fixed, revision:initialRevision}: Settings) {
  const [board, setBoard] = useState(initial)
  const revision = useRef(initialRevision)
  const writing = useRef(false)
  const [today, setToday] = useState(() => dayKey(new Date(), initial.timeZone))
  const [pinned, setPinned] = useState(fixed)
  const [editor, setEditor] = useState<Editor|null>(null)
  const [reviewing, setReviewing] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const scroller = useRef<HTMLElement>(null)
  const vertical = board.layout === 'vertical'
  const modeLabel = vertical ? '横向排列' : '纵向排列'
  const projects = board.projects
  const prev = useRef(projects.length)
  const edit = useCallback((next: Editor|null) => {setError(''); setEditor(next)}, [])

  const editing = !!editor || reviewing
  useLayoutEffect(() => {
    const refresh = () => setToday(dayKey(new Date(), board.timeZone))
    refresh()
    const timer = window.setInterval(refresh, 30_000)
    window.addEventListener('focus', refresh)
    document.addEventListener('visibilitychange', refresh)
    return () => {
      clearInterval(timer)
      window.removeEventListener('focus', refresh)
      document.removeEventListener('visibilitychange', refresh)
    }
  }, [board.timeZone])

  // Native asks for a short exclusive edit before committing a command batch.
  useLayoutEffect(() => {
    window.sprigBeginUpdate = () => {
      if (writing.current || editing || document.querySelector('dialog[open], input, textarea, [data-sorting], main :active')) return false
      writing.current = true
      document.body.inert = true
      return true
    }
    window.sprigEndUpdate = next => {
      try {
        if (next) {
          revision.current = next.revision
          flushSync(() => { setBoard(next.board); setError('') })
        }
      } finally {
        document.body.inert = false
        writing.current = false
      }
    }
  }, [editing])
  useLayoutEffect(() => {
    send({action:'editing', active:editing}).catch(err => setError(String(err)))
  }, [editing])

  useEffect(() => {
    const escape = (ev: KeyboardEvent) => {
      if (ev.key === 'Escape' && !ev.isComposing && !document.querySelector('dialog[open]')) send({action:'hide'})
    }
    window.addEventListener('keydown',escape)
    send({action:'ready'})
    return () => window.removeEventListener('keydown',escape)
  }, [])
  useLayoutEffect(() => {
    const node = scroller.current
    const added = projects.length > prev.current
    prev.current = projects.length
    if (!node) return
    const measure = () => {
      const style = getComputedStyle(node)
      const gap = parseFloat(style.columnGap)
      const width = node.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)
      const minWidth = parseFloat(style.getPropertyValue('--column-min'))
      const count = Math.max(1, Math.floor((width + gap) / (minWidth + gap)))
      node.style.setProperty('--columns', String(count))
    }
    measure()
    const observer = new ResizeObserver(measure)
    observer.observe(node)
    if (added) node.lastElementChild?.scrollIntoView({block:'nearest', inline:'nearest'})
    return () => observer.disconnect()
  }, [projects.length, vertical])

  async function save(next: Board) {
    if (writing.current || busy) return
    writing.current = true
    setBusy(true)
    setError('')
    try {
      revision.current = await send({action:'save', board:next, revision:revision.current})
      setBoard(next)
      if (editor) edit(null)
    } catch (err) { setError(String(err)) }
    finally { writing.current = false; setBusy(false) }
  }
  function setZone(zone: string) {
    const next = {...board}
    if (zone) next.timeZone = zone
    else delete next.timeZone
    save(next)
  }
  function toggle(project: Project, task: Task, flag: Flag) {
    save({...board, projects:projects.map(p => p.id !== project.id ? p :
      {...p, tasks:toggleTask(p.tasks, task.id, flag, new Date(), board.timeZone)})})
  }
  async function pin() {
    try {
      await send({action:'pin', pinned:!pinned})
      setPinned(!pinned)
    } catch(err) {setError(String(err))}
  }
  const create = <button {...stylex.props(s.primary)} aria-label="新建项目" onClick={() => edit({kind:'project'})}><Plus size={16} strokeWidth={2.25}/>新建项目</button>
  const pinLabel = pinned ? '取消固定' : '固定面板'
  return <div {...stylex.props(s.shell)}>
    <header {...stylex.props(s.bar)}>
      <h1 {...stylex.props(s.name)}>任务</h1>
      <span {...stylex.props(s.space)}/>
      <div {...stylex.props(s.tools)}>
        <button aria-label="收起" title="收起 (Esc)" onClick={() => send({action:'hide'})} {...stylex.props(s.icon)}><Minus size={18}/></button>
        <button aria-label={pinLabel} title={pinLabel} aria-pressed={pinned} onClick={pin}
          {...stylex.props(s.icon, pinned && s.active)}><Pin size={16} fill={pinned ? 'currentColor' : 'none'}/></button>
        {projects.length > 0 && <button {...stylex.props(s.icon)} aria-label={modeLabel} title={modeLabel}
          onClick={() => save({...board, layout:vertical ? 'horizontal' : 'vertical'})}>
          {vertical ? <Columns2 size={16}/> : <Rows2 size={16}/>}
        </button>}
        {projects.length > 0 && <button aria-label="回顾" title="回顾" disabled={busy} {...stylex.props(s.icon)}
          onClick={() => { setError(''); setReviewing(true) }}><CalendarRange size={16}/></button>}
      </div>
      {projects.length > 0 && create}
    </header>
    {error && !editing && <div role="alert" {...stylex.props(s.warning, s.boardWarning)}>{error}</div>}
    {projects.length === 0 ? <main {...stylex.props(s.empty)}>
      <div aria-hidden="true" {...stylex.props(s.sample)}>
        <span {...stylex.props(s.circle,s.checked)}><Check size={12} strokeWidth={3}/></span><i/>
        <span {...stylex.props(s.circle)}/><i/>
        <span {...stylex.props(s.circle)}/><i/>
      </div>
      <h2 {...stylex.props(s.heading)}>还没有项目</h2>
      <p {...stylex.props(s.hint)}>新建一个项目，记下第一件待办。</p>
      {create}
    </main> : <main {...stylex.props(s.board, vertical && s.stackedBoard)} ref={scroller} aria-label="项目看板"
      data-layout={vertical ? 'vertical' : 'horizontal'}
      onPointerDown={event => {
        if (busy) return
        beginDrag(event, move => {
          const next = reorder(board, move)
          if (next !== board) save(next)
        })
      }}>
      {projects.map(p => <Column key={p.id} project={p} vertical={vertical} edit={edit} toggle={toggle} today={today}
        rename={(project, title) => save(update(board, {kind:'project', project}, {title, note:''}))}/>)}
    </main>}
    {reviewing && <Review board={board} today={today} busy={busy} error={error} setZone={setZone}
      close={() => { setError(''); setReviewing(false) }}/>}
    {editor && <EditDialog today={today} editor={editor} change={edit} error={error} busy={busy}
      save={draft => save(update(board, editor, draft))}/>}
  </div>
}
const root = createRoot(document.getElementById('root')!)
send({action:'load'}).then(data => root.render(<BoardView {...data}/>))
  .catch(err => root.render(<main {...stylex.props(s.empty)} role="alert"><h2>未能打开任务</h2><p>{String(err)}</p></main>))
