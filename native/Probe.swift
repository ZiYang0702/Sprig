#if VERIFY
import AppKit
import WebKit

@MainActor
func startProbe(_ web: WKWebView, _ window: NSWindow, _ status: NSStatusBarButton?, showPanel: @escaping () -> Void) {
    NSLog("Probe started")
    let probe = PanelProbe(web, window, status, showPanel: showPanel)
    Timer.scheduledTimer(withTimeInterval: 0.032, repeats: true) { _ in
        Task { @MainActor in await probe.poll() }
    }
}

@MainActor
private final class PanelProbe {
    let web: WKWebView
    let window: NSWindow
    weak var status: NSStatusBarButton?
    let showPanel: () -> Void
    let root = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SPRIG_RUN"]!)
    let session = ProcessInfo.processInfo.environment["SPRIG_TOKEN"]!
    var pending = false
    var recording = false
    var snapping = false
    var frame = 0
    var lastFrame = 0.0

    init(_ web: WKWebView, _ window: NSWindow, _ status: NSStatusBarButton?, showPanel: @escaping () -> Void) {
        self.web = web
        self.window = window
        self.status = status
        self.showPanel = showPanel
    }

    func poll() async {
        let now = ProcessInfo.processInfo.systemUptime
        if recording && !snapping && now - lastFrame >= 0.095 {
            snapping = true
            lastFrame = now
            do {
                try await snapshot(String(format:"frames/%06d.png", frame))
                frame += 1
            } catch {
                recording = false
                try? Data(error.localizedDescription.utf8).write(to: root.appendingPathComponent("capture-error"))
            }
            snapping = false
        }
        guard !pending, let data = try? Data(contentsOf: root.appendingPathComponent("command")),
              let command = try? JSONDecoder().decode([String].self, from: data),
              command.count >= 3, command[0] == session, UUID(uuidString: command[1]) != nil else { return }
        NSLog("Command %@",command[2])
        pending = true
        defer { pending = false }
        try? FileManager.default.removeItem(at: root.appendingPathComponent("command"))
        let action = command[2]
        var reply: [String:Any]
        do {
            let result = try await perform(action, Array(command.dropFirst(3)))
            reply = ["ok":true,"result":result,"pid":ProcessInfo.processInfo.processIdentifier]
        } catch {
            reply = ["ok":false,"error":String(describing:error)]
        }
        do {
            try JSONSerialization.data(withJSONObject:reply).write(to:root.appendingPathComponent(command[1]),options:.atomic)
            NSLog("Replied %@",command[2])
        } catch { NSLog("Reply error %@",String(describing:error)) }
        if action == "quit" { NSApp.terminate(nil) }
    }

    func snapshot(_ name:String) async throws {
        let config = WKSnapshotConfiguration()
        config.snapshotWidth = NSNumber(value:Double(web.bounds.width))
        let image = try await web.takeSnapshot(configuration:config)
        guard let cg = image.cgImage(forProposedRect:nil,context:nil,hints:nil),
              let colorSpace = CGColorSpace(name:CGColorSpace.sRGB),
              let context = CGContext(data:nil,width:cg.width,height:cg.height,bitsPerComponent:8,
                                      bytesPerRow:0,space:colorSpace,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)
        else { throw CocoaError(.fileWriteUnknown) }
        let rect = CGRect(x:0,y:0,width:cg.width,height:cg.height)
        context.setFillColor(red:0.965,green:0.969,blue:0.957,alpha:1)
        context.fill(rect)
        context.draw(cg,in:rect)
        guard let rendered = context.makeImage(),
              let data = NSBitmapImageRep(cgImage:rendered).representation(using:.png,properties:[:])
        else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to:root.appendingPathComponent(name),options:.atomic)
    }

    func perform(_ action:String, _ args:[String]) async throws -> Any {
        switch action {
        case "quit": return true
        case "record":
            frame = 0
            recording = true
            return true
        case "stop":
            recording = false
            while snapping { try await Task.sleep(nanoseconds:20_000_000) }
            return frame
        case "shot":
            try await snapshot("panel.png")
            return true
        case "drag":
            // Deliver only to this probe's WebKit view. Never post desktop events.
            let coords = args.compactMap(Double.init)
            guard coords.count == 4 else { throw CocoaError(.coderInvalidValue) }
            let start = NSPoint(x: coords[0], y: coords[1])
            let end = NSPoint(x: coords[2], y: coords[3])
            guard web.bounds.contains(start), web.bounds.contains(end),
                  let target = web.hitTest(web.convert(start, to: web.superview)) else {
                throw CocoaError(.coderInvalidValue)
            }
            for i in 0...9 {
                let t = min(1, CGFloat(i) / 8)
                let point = NSPoint(x: start.x + (end.x-start.x)*t, y: start.y + (end.y-start.y)*t)
                let type: NSEvent.EventType = i == 0 ? .leftMouseDown : i == 9 ? .leftMouseUp : .leftMouseDragged
                guard let event = NSEvent.mouseEvent(with: type, location: web.convert(point, to: nil),
                    modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: i, clickCount: 1, pressure: 1)
                    else { throw CocoaError(.coderInvalidValue) }
                switch type {
                case .leftMouseDown: target.mouseDown(with: event)
                case .leftMouseUp: target.mouseUp(with: event)
                default: target.mouseDragged(with: event)
                }
                try await Task.sleep(nanoseconds: 40_000_000)
            }
            try await Task.sleep(nanoseconds: 180_000_000)
            return true
        case "compact":
            window.setContentSize(NSSize(width: 420, height: 340))
            try await Task.sleep(nanoseconds: 180_000_000)
            return true
        case "show":
            showPanel()
            return true
        case "click-status":
            status?.performClick(nil)
            return window.isVisible
        default: break
        }
        let script = """
        const scope = document.querySelector('dialog[open]') || document;
        const targets = Array.from(scope.querySelectorAll('[aria-label]'));
        if (action === 'inspect' || action === 'doctor') {
            const heading = document.querySelector('header h1');
            const graphic = 'svg,img,picture,canvas,[role=img]';
            const previous = heading?.previousElementSibling;
            const projects = Array.from(document.querySelectorAll('main section[aria-label]')).map(section=>({
              name:section.getAttribute('aria-label'),
              tasks:Array.from(section.querySelectorAll('button[aria-label^="编辑 "]')).map(button=>{
                const walker = document.createTreeWalker(button, NodeFilter.SHOW_TEXT);
                const runs = [];
                while (walker.nextNode()) {
                  const node = walker.currentNode;
                  const css = getComputedStyle(node.parentElement);
                  let decorations = '';
                  for (let el=node.parentElement; el!==button.parentElement; el=el.parentElement) {
                    decorations += ' '+getComputedStyle(el).textDecorationLine;
                  }
                  runs.push({text:node.data,bold:Number(css.fontWeight)>=700,
                    underline:decorations.includes('underline'),strike:decorations.includes('line-through')});
                }
                const time = button.parentElement.querySelector('time[datetime]');
                const rect = time?.getBoundingClientRect();
                const actions = time?.previousElementSibling.getBoundingClientRect();
                const count = section.querySelector('[data-project-head] button[title="编辑项目"]');
                const date = time ? {value:time.dateTime,label:time.textContent.trim(),
                  fits:rect.width>0 && button.getBoundingClientRect().right<=actions.left && actions.right<=rect.left,
                  aligned:Math.abs(rect.right - (count.getBoundingClientRect().right - parseFloat(getComputedStyle(count).paddingRight))) < 1,
                  matchesCount:['color','fontSize','fontVariantNumeric'].every(key=>getComputedStyle(time)[key]===getComputedStyle(count)[key])} : null;
                return {title:button.getAttribute('aria-label').slice(3),runs,date,
                  opacity:Number(getComputedStyle(button).opacity)};
              })
            }));
            const geometry = el => {
              const rect = el.getBoundingClientRect();
              let left=Math.max(0,rect.left), top=Math.max(0,rect.top);
              let right=Math.min(innerWidth,rect.right), bottom=Math.min(innerHeight,rect.bottom);
              for (let parent=el.parentElement; parent; parent=parent.parentElement) {
                const css=getComputedStyle(parent);
                const clip=parent.getBoundingClientRect();
                if (css.overflowX!=='visible') {
                  left=Math.max(left,clip.left+parent.clientLeft);
                  right=Math.min(right,clip.left+parent.clientLeft+parent.clientWidth);
                }
                if (css.overflowY!=='visible') {
                  top=Math.max(top,clip.top+parent.clientTop);
                  bottom=Math.min(bottom,clip.top+parent.clientTop+parent.clientHeight);
                }
              }
              return {rect:[rect.x,rect.y,rect.width,rect.height],
                visible:[left,top,Math.max(0,right-left),Math.max(0,bottom-top)]};
            };
            const textPoint = button => {
              if (!button) return null;
              const walker=document.createTreeWalker(button,NodeFilter.SHOW_TEXT);
              while (walker.nextNode()) {
                const node=walker.currentNode;
                const index=node.data.search(/\\S/);
                if (index<0) continue;
                const range=document.createRange();
                range.setStart(node,index);
                range.setEnd(node,index+1);
                const rect=range.getBoundingClientRect();
                if (rect.width && rect.height) return [rect.x+rect.width/2,rect.y+rect.height/2];
              }
              return null;
            };
            const board=document.querySelector('main[aria-label="项目看板"]');
            function isVisible(button) {
              const rect=button.getBoundingClientRect();
              const hit=document.elementFromPoint(rect.x+rect.width/2,rect.y+rect.height/2);
              return !!hit && button.contains(hit);
            }
            const dragGeometry=action==='inspect' && board ? {
              layout:board.getAttribute('data-layout'), viewport:[innerWidth,innerHeight],
              board:geometry(board), dialog:scope!==document,
              projects:Array.from(board.querySelectorAll('section[aria-label]')).map(section=>({
                name:section.getAttribute('aria-label'), ...geometry(section),
                start:textPoint(section.querySelector('button[aria-label^="重命名项目 "]')),
                tasks:Array.from(section.querySelectorAll('article')).flatMap(article=>{
                  const button=article.querySelector('button[aria-label^="编辑 "]');
                  return button ? [{title:button.getAttribute('aria-label').slice(3),
                    ...geometry(article), start:textPoint(button)}] : [];
                })
              }))
            } : null;
            return {labels:targets.map(el=>el.getAttribute('aria-label')),text:document.body.innerText,
              visibleLabels:targets.filter(isVisible).map(el=>el.getAttribute('aria-label')),
              dialogText:scope===document ? null : scope.innerText,
              footer:!!document.querySelector('footer'),
              toolbar:Array.from(document.querySelectorAll('header button[aria-label]'))
                .sort((a,b)=>a.getBoundingClientRect().left-b.getBoundingClientRect().left)
                .map(button=>button.getAttribute('aria-label')),
              horizontalBarHidden:!board || getComputedStyle(board).scrollbarWidth==='none' ||
                getComputedStyle(board,'::-webkit-scrollbar').display==='none',
              checks:Array.from(document.querySelectorAll('[role=checkbox]')).map(el=>{
                const css=getComputedStyle(el.firstElementChild);
                return {fill:css.backgroundColor, checked:el.getAttribute('aria-checked'), border:css.borderTopStyle, width:css.borderTopWidth};
              }), sizes:Array.from(document.querySelectorAll('main,section>div[aria-label]')).map(el=>[el.clientHeight,el.scrollHeight]),
              positions:Array.from(document.querySelectorAll('main,section>div[aria-label]')).map(el=>[el.scrollLeft,el.scrollTop]),
              ready:!!document.querySelector('main'),title:document.title,
              heading:{text:heading?.innerText ?? '',graphic:!!(heading?.querySelector(graphic) ||
                previous?.matches(graphic) || previous?.querySelector(graphic))},projects,dragGeometry,
              addVisible:Array.from(document.querySelectorAll('[data-project-head] [aria-label^="添加待办到 "]')).map(isVisible),
              focus:document.activeElement?.getAttribute('aria-label'),
              fields:targets.filter(el=>el.matches('input,textarea')).map(el=>el.value)};
        }
        const matches = targets.filter(el=>el.getAttribute('aria-label')===args[0]);
        if (!matches.length || (matches.length > 1 && !args[2])) throw Error('找不到唯一控件 '+args[0]);
        const el = matches[Number(args[2] || 1)-1];
        if (!el || el.disabled || !el.getClientRects().length) throw Error('控件不可用 '+args[0]);
        el.scrollIntoView({block:'nearest',inline:'nearest'});
        if (action === 'click' && el.matches('button')) {
            if (el.dispatchEvent(new MouseEvent('mousedown',{bubbles:true,cancelable:true}))) el.focus();
            el.dispatchEvent(new MouseEvent('click',{bubbles:true,cancelable:true,detail:1}));
        } else if (action === 'dblclick' && el.matches('button')) {
            el.focus();
            el.dispatchEvent(new MouseEvent('dblclick',{bubbles:true,cancelable:true,detail:2}));
        } else if (action === 'key') {
            el.focus();
            for (const type of ['keydown','keyup']) {
                el.dispatchEvent(new KeyboardEvent(type,{bubbles:true,cancelable:true,key:args[1]}));
            }
        } else if (action === 'select' && el.matches('input,textarea')) {
            const [start,end] = args[1].split(',').map(Number);
            if (!Number.isInteger(start) || !Number.isInteger(end) || start<0 || end<start || end>el.value.length)
                throw Error('选区无效 '+args[1]);
            el.focus();
            el.setSelectionRange(start,end);
            if (el.selectionStart!==start || el.selectionEnd!==end) throw Error('选区设置失败');
        } else if (action === 'choose' && el.matches('select,input[type=date]')) {
            const proto=el.matches('select') ? HTMLSelectElement.prototype : HTMLInputElement.prototype;
            Object.getOwnPropertyDescriptor(proto,'value').set.call(el,args[1]);
            if (el.value!==args[1]) throw Error('没有该选项');
            el.dispatchEvent(new Event('change',{bubbles:true}));
        } else if (action === 'fill' && el.matches('input,textarea')) {
            el.focus(); el.select();
            document.execCommand(args[1] ? 'insertText':'delete',false,args[1]);
            if (el.value!==args[1]) throw Error('输入失败');
        } else if (action === 'scroll') {
            const [x,y] = args[1].split(',').map(Number);
            el.scrollBy(x,y);
            return [el.scrollLeft,el.scrollTop];
        } else throw Error('无效操作');
        return true;
        """
        let input = try JSONEncoder().encode([action]+args)
        let expression = "((action,...args)=>{" + script + "})(..." + String(decoding:input,as:UTF8.self) + ")"
        NSLog("Evaluating %@",action)
        let result = try await web.evaluateJavaScript(expression)
        NSLog("Evaluated %@",action)
        if ["click","dblclick","fill","key","choose"].contains(action) { try await Task.sleep(nanoseconds:140_000_000) }
        if let info = result as? [String:Any] {
            var native: [String:Any] = ["visible":window.isVisible,"frame":NSStringFromRect(window.frame)]
            if action == "inspect", let primary = NSScreen.screens.first, let screen = window.screen {
                func quartzRect(_ rect: NSRect) -> [CGFloat] {
                    [rect.minX, primary.frame.maxY-rect.maxY, rect.width, rect.height]
                }
                native["windowKey"] = window.isKeyWindow
                if let status {
                    native["statusIcon"] = status.imagePosition == .imageOnly &&
                        status.image?.isTemplate == true && status.title.isEmpty
                }
                native["panelFrame"] = quartzRect(window.frame)
                native["screenFrame"] = quartzRect(screen.visibleFrame)
                native["webFrame"] = quartzRect(window.convertToScreen(web.convert(web.bounds, to:nil)))
            }
            return info.merging(native) { a,_ in a }
        }
        return result
    }
}
#endif
