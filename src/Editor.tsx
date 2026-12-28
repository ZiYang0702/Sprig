import {useLayoutEffect, useRef, useState, type KeyboardEvent} from 'react'
import {Bold, CalendarClock, Pin, Star, Strikethrough, Trash2, Underline, X} from 'lucide-react'
import * as stylex from '@stylexjs/stylex'
import type {Draft, Editor} from './model'
import {covers, moveMarks, toggleMark, type Mark} from './marks'
import {dayKey} from './calendar'
import {Formatted} from './Formatted'
import {s} from './styles'

type Props = {
  today?: string
  editor: Editor
  change: (editor: Editor | null) => void
  save: (draft: Draft) => void
  busy: boolean
  error: string
}
type Field = 'title' | 'note'
const formats = [
  {style:'bold', label:'加粗', Icon:Bold, key:'b'},
  {style:'underline', label:'下划线', Icon:Underline, key:'u'},
  {style:'strike', label:'删除线', Icon:Strikethrough, key:'x'}
] as const

function nextDay(today: string) {
  const day = new Date(today + 'T00:00:00Z')
  day.setUTCDate(day.getUTCDate() + 1)
  return day.toISOString().slice(0, 10)
}

export function EditDialog({editor, change, save, busy, error, today = dayKey(new Date())}: Props) {
  const dialog = useRef<HTMLDialogElement>(null)
  const title = useRef<HTMLInputElement>(null)
  const note = useRef<HTMLTextAreaElement>(null)
  const project = editor.kind === 'project'
  const task = project ? undefined : editor.task
  const deleting = editor.kind === 'delete'
  const [draft, setDraft] = useState<Draft>(task ?? {title:project ? editor.project?.name ?? '' : '', note:''})
  const canSchedule = editor.kind === 'task' && !task?.done
  const dateInput = useRef<HTMLInputElement>(null)
  const [dateEdited, setDateEdited] = useState(false)
  // An untouched, already-due date must not block edits to the title or notes.
  const followUpOn = dateEdited || (draft.followUpOn && draft.followUpOn > today) ? draft.followUpOn : undefined
  function changeDate(value?: string) {
    setDateEdited(true)
    setDraft({...draft, followUpOn:value})
  }
  const [showDate, setShowDate] = useState(!!followUpOn)
  const tomorrow = nextDay(today)
  const [field, setField] = useState<Field>('title')
  const [selection, setSelection] = useState({start:0, end:0})
  const key = field === 'title' ? 'titleMarks' : 'noteMarks'
  const marks = draft[key] ?? []
  const range = selection.start === selection.end ? {start:0, end:draft[field].length} : selection
  const heading = deleting ? (task ? '删除待办' : '删除项目') :
    project ? (editor.project ? '编辑项目' : '新建项目') : (task ? '编辑待办' : '添加待办')
  const submit = deleting ? '确认删除' : project && !editor.project ? '创建' : '保存'

  useLayoutEffect(() => {
    dialog.current?.showModal()
    title.current?.select()
  }, [])

  function format(style: Mark['style']) {
    const input = field === 'title' ? title.current : note.current
    if (!input?.value) return
    const start = input.selectionStart ?? 0
    const end = input.selectionEnd ?? 0
    const target = start === end ? {start:0, end:input.value.length} : {start, end}
    setDraft({...draft, [key]:toggleMark(marks, {...target, style})})
    input.focus()
    input.setSelectionRange(start, end)
  }

  function bind(name: Field) {
    const markKey = name === 'title' ? 'titleMarks' : 'noteMarks'
    function select({currentTarget:input}: {currentTarget: HTMLInputElement | HTMLTextAreaElement}) {
      setField(name)
      setSelection({start:input.selectionStart ?? 0, end:input.selectionEnd ?? 0})
    }
    return {
      value: draft[name],
      onFocus: select,
      onSelect: select,
      onChange({currentTarget:input}: {currentTarget: HTMLInputElement | HTMLTextAreaElement}) {
        const updated = moveMarks(draft[markKey] ?? [], draft[name], input.value, input.selectionStart ?? 0)
        setDraft({...draft, [name]:input.value, [markKey]:updated})
      },
      onKeyDown(ev: KeyboardEvent<HTMLInputElement | HTMLTextAreaElement>) {
        if (!ev.metaKey || ev.nativeEvent.isComposing || project) return
        if (ev.key === 'Enter') {
          ev.preventDefault()
          ev.currentTarget.form?.requestSubmit()
        }
        const command = formats.find(f => f.key === ev.key.toLowerCase() && ev.shiftKey === (f.key === 'x'))
        if (command) {
          ev.preventDefault()
          format(command.style)
        }
      }
    }
  }
  const star = draft.starred ? '取消星标' : '加星标'
  const pin = draft.pinned ? '取消置顶' : '置顶'
  return <dialog ref={dialog} aria-label={heading} onCancel={ev => {ev.preventDefault(); if (!busy) change(null)}}>
    <form {...stylex.props(s.form)} onSubmit={ev => {
      ev.preventDefault()
      if (!busy && (deleting || draft.title.trim())) save(draft)
    }}>
      <div {...stylex.props(s.row)}>
        <h2 {...stylex.props(s.heading)}>{heading}</h2>
        <span {...stylex.props(s.space)}/>
        <button type="button" disabled={busy} aria-label="关闭编辑" {...stylex.props(s.icon)} onClick={() => change(null)}><X size={16}/></button>
      </div>
      {deleting ? <p {...stylex.props(s.message)}>确定删除「{task?.title ?? editor.project.name}」{task ? '' : '和其中的全部待办'}吗？此操作无法撤销。</p> :
        <>
          <input ref={title} aria-label={project ? '项目名称' : '待办内容'} placeholder={project ? '项目名称' : '待办内容'}
            {...bind('title')} required autoComplete="off" />
          {!project && <>
            <textarea rows={3} ref={note} aria-label="备注" placeholder="备注（选填）" {...bind('note')}/>
            <div {...stylex.props(s.row)}>
              {formats.map(({style, label, Icon}) => {
                const active = covers(marks, {...range, style})
                return <button type="button" key={style} {...stylex.props(s.icon, active && s.selected)}
                  title={label+' · '+(style === 'strike' ? '⇧⌘X' : style === 'bold' ? '⌘B' : '⌘U')}
                  aria-label={label} aria-pressed={active} onMouseDown={ev => ev.preventDefault()}
                  onClick={() => format(style)}><Icon size={16}/></button>
              })}
              <span {...stylex.props(s.space)}/>
              {canSchedule && <button type="button" {...stylex.props(s.icon, (showDate || !!followUpOn) && s.selected)}
                title={followUpOn ? '跟进日期 '+followUpOn : '设置跟进日期'} aria-label="设置跟进日期"
                aria-expanded={showDate} onClick={() => { if (dateInput.current?.reportValidity() !== false) setShowDate(!showDate) }}>
                <CalendarClock size={16}/>
              </button>}
              <button type="button" {...stylex.props(s.icon, draft.starred && s.star)} title={star}
                aria-label={star} aria-pressed={!!draft.starred} onClick={() => setDraft({...draft, starred:!draft.starred})}>
                <Star size={17} fill={draft.starred ? 'currentColor' : 'none'}/>
              </button>
              <button type="button" {...stylex.props(s.icon, draft.pinned && s.active)} title={pin}
                aria-label={pin} aria-pressed={!!draft.pinned} onClick={() => setDraft({...draft, pinned:!draft.pinned})}>
                <Pin size={16} fill={draft.pinned ? 'currentColor' : 'none'}/>
              </button>
            </div>
            {canSchedule && showDate && <div {...stylex.props(s.row, s.dateRow)}>
              <button type="button" {...stylex.props(s.light, s.dateAction)} aria-label="明天跟进"
                onClick={() => changeDate(tomorrow)}>明天</button>
              <input ref={dateInput} type="date" aria-label="跟进日期" min={tomorrow} max="9999-12-31"
                required={followUpOn !== undefined} value={followUpOn ?? ''} {...stylex.props(s.dateInput)}
                onChange={ev => changeDate(ev.currentTarget.value)}/>
              {followUpOn !== undefined && <button type="button" aria-label="提前恢复" {...stylex.props(s.light, s.dateAction)}
                onClick={() => changeDate()}>提前恢复</button>}
            </div>}
            {!!marks.length && <div {...stylex.props(s.preview)} aria-label="格式预览">
              <Formatted text={draft[field]} marks={marks}/>
            </div>}
          </>}
        </>}
      {error && <p role="alert" {...stylex.props(s.warning)}>{error}</p>}
      <div {...stylex.props(s.row, s.actions)}>
        {!deleting && editor.project && (project || task) &&
          <button type="button" disabled={busy} {...stylex.props(s.danger)} aria-label={project ? '删除项目' : '删除待办'}
            onClick={() => change({kind:'delete', project:editor.project!, task})}><Trash2 size={15}/>删除</button>}
        <span {...stylex.props(s.space)}/>
        <button type="button" {...stylex.props(s.light)} aria-label="取消" disabled={busy} onClick={() => change(null)}>取消</button>
        <button type="submit" {...stylex.props(s.primary, deleting && s.red)}
          disabled={busy || (!deleting && !draft.title.trim())} aria-label={submit}>{submit}</button>
      </div>
    </form>
  </dialog>
}
