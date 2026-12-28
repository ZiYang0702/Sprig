import * as stylex from '@stylexjs/stylex'

export const s = stylex.create({
  shell: {
    height:'100vh', display:'flex', flexDirection:'column',
    backgroundImage:'linear-gradient(120deg, rgba(252,252,251,.79), rgba(241,241,239,.69) 49%, rgba(248,248,246,.75))'
  },
  bar: {display:'flex', alignItems:'center', gap:10, padding:'0 18px 0 23px', height:62, flexShrink:0},
  name: {fontSize:21, fontWeight:650, letterSpacing:'.02em'},
  space: {flexGrow:1},
  tools: {
    display:'flex', alignItems:'center', borderRadius:20, padding:2,
    backgroundColor:'rgba(255,255,255,.62)', boxShadow:'var(--glass)'
  },
  icon: {
    width:30, height:30, borderRadius:15, color:'var(--secondary)',
    backgroundColor:{default:'transparent', ':hover':'var(--hover)'}
  },
  primary: {
    height:34, padding:'0 15px', fontSize:13, fontWeight:550, borderRadius:19,
    color:'#302000', backgroundColor:{default:'var(--accent)', ':hover':'#efaa19'},
    boxShadow:'0 2px 5px rgba(143,95,0,.14), inset 0 1px 1px rgba(255,255,255,.24)'
  },
  board: {
    display:'flex', gap:14, padding:'1px 16px 16px', flexGrow:1, minHeight:0,
    overflowX:'auto', overflowY:'hidden', scrollPaddingInline:16
  },
  column: {
    display:'flex', flexDirection:'column', overflow:'hidden', flexShrink:0, flexGrow:1,
    flexBasis:'calc((100% + 14px) / var(--columns, 1) - 14px)', minWidth:'var(--column-min)', maxWidth:'100%',
    borderRadius:20, backgroundColor:'rgba(255,255,255,.74)',
    boxShadow:'0 2px 5px rgba(0,0,0,.055), inset 0 0 0 1px rgba(255,255,255,.82)'
  },
  stackedColumn: {flexBasis:'auto', flexGrow:0, minWidth:0, width:'100%', overflow:'visible'},
  stackedList: {overflowY:'visible', flexShrink:0},
  stackedBoard: {flexDirection:'column', overflowX:'hidden', overflowY:'auto', scrollPaddingTop:55},
  head: {display:'flex', flexShrink:0, alignItems:'center', gap:7, padding:'14px 12px 11px 17px'},
  stackedHead: {position:'sticky', top:0, zIndex:1, backgroundColor:'#fdfdfd', borderRadius:'20px 20px 0 0'},
  projectName: {flexGrow:1, minWidth:0, fontSize:16, fontWeight:620, lineHeight:'30px'},
  nameButton: {
    display:'block', width:'100%', overflow:'hidden', textOverflow:'ellipsis', whiteSpace:'nowrap',
    textAlign:'left', cursor:'grab'
  },
  rename: {padding:'0 6px', marginLeft:-6, height:30, borderRadius:7},
  numbers: {color:'var(--secondary)', fontSize:12, fontVariantNumeric:'tabular-nums'},
  count: {
    padding:'0 7px', height:26, borderRadius:14,
    backgroundColor:{default:'transparent', ':hover':'var(--hover)'}
  },
  list: {overflowY:'auto', minHeight:0, padding:'0 7px 9px', overscrollBehaviorY:'contain'},
  history: {
    width:'100%', height:34, padding:'0 12px 0 10px', justifyContent:'flex-start', fontWeight:550,
    backgroundColor:{default:'transparent', ':hover':'var(--hover)'}
  },
  waiting: {height:34, padding:'0 12px 0 10px', fontWeight:550},
  historyCount: {marginLeft:'auto'},
  task: {
    position:'relative', display:'flex', alignItems:'flex-start', borderRadius:11,
    backgroundColor:{default:'transparent', ':hover':'var(--hover)', ':focus-within':'var(--hover)'}
  },
  check: {padding:'13px 9px 12px 10px'},
  circle: {
    width:17, height:17, display:'inline-flex', justifyContent:'center', alignItems:'center',
    borderRadius:'50%', borderWidth:1.5, borderStyle:'solid', borderColor:'#b4b4b4', transition:'all .17s ease'
  },
  checked: {backgroundColor:'var(--accent)', borderColor:'var(--accent)', color:'white'},
  content: {
    flexGrow:1, flexBasis:0, minWidth:0, flexDirection:'column', alignItems:'stretch', gap:3, textAlign:'left',
    padding:'11px 9px 12px 0', overflowWrap:'anywhere', whiteSpace:'pre-wrap'
  },
  taskTitle: {color:'#454545', fontSize:14, fontWeight:480, lineHeight:'21px', paddingRight:46},
  note: {fontSize:13, color:'var(--secondary)', lineHeight:'19px'},
  datedTitle: {paddingRight:0},
  completionDate: {
    flexShrink:0, whiteSpace:'nowrap', lineHeight:'21px', marginTop:11, marginRight:12
  },
  quick: {display:'flex', position:'absolute', top:9, right:4},
  datedQuick: {position:'static', flexShrink:0, marginTop:9, marginRight:4},
  mini: {
    color:'var(--secondary)', width:24, height:24, borderRadius:12,
    backgroundColor:{default:'transparent', ':hover':'rgba(255,255,255,.94)'}
  },
  star: {color:'var(--accent)'},
  active: {color:'var(--accent)'},
  add: {
    width:28, height:28, color:'var(--accent-ink)', borderRadius:14,
    backgroundColor:{default:'var(--accent-wash)', ':hover':'rgba(252,184,39,.28)'}
  },
  boardWarning: {padding:'0 21px 8px', fontSize:12},
  empty: {display:'flex', flexDirection:'column', flexGrow:1, justifyContent:'center', alignItems:'center', gap:9, paddingBottom:23},
  sample: {
    display:'grid', gridTemplateColumns:'17px 1fr', alignItems:'center', gap:'8px 10px',
    width:119, padding:'15px 16px', marginBottom:10, borderRadius:20, transform:'rotate(-5deg)',
    backgroundColor:'rgba(255,255,255,.83)', boxShadow:'var(--glass), 0 9px 20px #00000012'
  },
  heading: {fontSize:17, fontWeight:620},
  hint: {fontSize:13, color:'var(--secondary)', marginBottom:8},
  form: {display:'flex', flexDirection:'column', padding:{default:'18px 21px 20px','@media (max-height: 430px)':'10px 15px 12px'},
    gap:{default:12,'@media (max-height: 430px)':7}},
  row: {display:'flex', alignItems:'center', gap:5},
  dateRow: {flexWrap:'wrap'},
  dateInput: {flexGrow:1, flexBasis:140, width:'auto', height:34, padding:'4px 8px', fontSize:13},
  dateAction: {padding:'0 10px'},
  actions: {gap:9, paddingTop:5},
  selected: {color:'var(--accent-ink)', backgroundColor:'var(--accent-wash)'},
  preview: {
    padding:'9px 12px', whiteSpace:'pre-wrap', overflowWrap:'anywhere', backgroundColor:'var(--hover)',
    borderRadius:10, lineHeight:1.5, maxHeight:'19vh', overflowY:'auto'
  },
  message: {lineHeight:1.65, overflowWrap:'anywhere', color:'var(--secondary)'},
  warning: {color:'#b73330', overflow:'auto', maxHeight:50, overflowWrap:'anywhere'},
  light: {fontWeight:500, fontSize:13, height:34, padding:'0 16px', borderRadius:18, backgroundColor:{default:'white', ':hover':'#f3f3f2'}, boxShadow:'var(--glass)'},
  danger: {fontSize:13, height:32, padding:'0 8px', borderRadius:16, color:'#cc3932', backgroundColor:{default:'transparent', ':hover':'#ffebe9'}},
  red: {color:'white', backgroundColor:{default:'#d9362e', ':hover':'#c42b25'}}
})
