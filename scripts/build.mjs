import { build } from 'esbuild'
import { transformFileSync } from '@babel/core'
import stylex from '@stylexjs/babel-plugin'
import { mkdirSync, mkdtempSync, readdirSync, writeFileSync, copyFileSync, readFileSync, symlinkSync } from 'node:fs'
import { embedSparkle, sparkle } from './sparkle.mjs'
import { execFileSync } from 'node:child_process'

const verify = process.argv.includes('--verify')
const {version,build:revision,publicKey} = JSON.parse(readFileSync('scripts/version.json'))
const dmg = process.argv.includes('--dmg')
if (dmg && verify) throw Error('Cannot distribute a verification build')
mkdirSync('.build', {recursive:true})
const output = dmg ? mkdtempSync('.build/volume-') : 'dist'
const name = verify ? 'SprigVerify' : 'Sprig'
const displayName = verify ? '任务验证' : '任务'
const app = output + '/' + (verify ? name : displayName) + '.app'
const contents = app + '/Contents'
const resources = contents + '/Resources'
const run = (command, ...args) => execFileSync(command, args, {stdio:['ignore','pipe','inherit']})
mkdirSync(contents + '/MacOS', { recursive:true })
mkdirSync(resources, { recursive:true })
const rules = []
const linker = verify ? [] : embedSparkle(contents)
await build({
  entryPoints:['src/app.tsx'], bundle:true, minify:true, target:'safari16',
  format:'iife', jsx:'automatic', outfile: resources + '/app.js',
  plugins:[{name:'stylex', setup(ctx) {
    ctx.onLoad({filter:/\.tsx?$/}, ({path}) => {
      const result = transformFileSync(path,{
        presets:['@babel/preset-typescript'],
        plugins:[[stylex,{dev:false, runtimeInjection:false, unstable_moduleResolution:{type:'commonJS'}}]]
      })
      rules.push(...(result.metadata.stylex ?? []))
      return {contents:result.code,loader:'jsx'}
    })
  }}]
})
if (!rules.length) throw Error('No StyleX output')
writeFileSync(resources + '/app.css', stylex.processStylexRules(rules))
copyFileSync('src/index.html',resources + '/index.html')
copyFileSync('src/base.css',resources + '/base.css')
copyFileSync('assets/StatusCatTemplate.svg',resources + '/StatusCatTemplate.svg')
const notices = ['react', 'react-dom', 'scheduler', 'lucide-react'].map(pkg =>
  pkg + '\n' + readFileSync('node_modules/' + pkg + '/LICENSE', 'utf8'))
if (!verify) notices.push('Sparkle\n' + readFileSync(sparkle+'/LICENSE','utf8'))
writeFileSync(resources + '/ThirdPartyNotices.txt', notices.join('\n'))
{
  run('swift','-module-cache-path','.build/cache','scripts/icon.swift')
  function chunk(type, data) {
    const head = Buffer.alloc(8)
    head.write(type)
    head.writeUInt32BE(8+data.length,4)
    return Buffer.concat([head,data])
  }
  const icons = [16,32,128,256,512].flatMap((size,i) =>
    [['icp4','icp5','ic07','ic08','ic09'][i],['ic11','ic12','ic13','ic14','ic10'][i]].map((id,retina) =>
      chunk(id, readFileSync('.build/Sprig.iconset/icon_'+size+'x'+size+(retina?'@2x':'')+'.png'))))
  writeFileSync('.build/Sprig.icns',chunk('icns',Buffer.concat(icons)))
}
copyFileSync('.build/Sprig.icns',resources + '/Sprig.icns')
const plist = {
  CFBundleExecutable:name,CFBundleName:displayName,CFBundleDisplayName:displayName,
  CFBundleIdentifier:'local.sprig.'+name.toLowerCase(), CFBundleVersion:String(revision), CFBundleShortVersionString:version,
  CFBundleIconFile:'Sprig',CFBundlePackageType:'APPL',LSMinimumSystemVersion:'14.0'
}
if (!verify) Object.assign(plist, {
  SUFeedURL:'https://github.com/ZiYang0702/Sprig/releases/latest/download/appcast.xml',
  SUPublicEDKey:publicKey
})
const updateDefaults = verify ? '' :
  '<key>SUEnableAutomaticChecks</key><true/><key>SUAutomaticallyUpdate</key><true/>'+
  '<key>SUScheduledCheckInterval</key><integer>14400</integer>'+
  '<key>SURequireSignedFeed</key><true/><key>SURequireFeedBundleIdentifier</key><true/>'+
  '<key>SUVerifyUpdateBeforeExtraction</key><true/><key>SUAllowsPackageUpdates</key><false/>'
writeFileSync(contents+'/Info.plist','<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>'+updateDefaults+
  Object.entries(plist).map(([k,v])=>'<key>'+k+'</key><string>'+v+'</string>').join('')+
  '<key>LSUIElement</key><true/><key>NSHighResolutionCapable</key><true/></dict></plist>')
const sources = readdirSync('native').filter(f=>f.endsWith('.swift') && (verify || f!=='Probe.swift')).map(f=>'native/'+f)
const executable = contents + '/MacOS/' + name
const architectures = dmg ? ['arm64','x86_64'] : [process.arch==='arm64'?'arm64':'x86_64']
const binaries = architectures.map(arch => {
  const binary = dmg ? output + '-' + arch : executable
  run('swiftc','-Osize','-module-cache-path','.build/cache','-target',arch+'-apple-macosx14.0',
    '-file-prefix-map',process.cwd()+'=.',...(verify?['-D','VERIFY']:linker),...sources,'-o',binary)
  return binary
})
if (dmg) run('lipo','-create',...binaries,'-output',executable)
run('codesign','--force','--sign','-',app)
run('codesign','--verify','--deep','--strict','--all-architectures',app)
if (dmg) {
  mkdirSync('dist', {recursive:true})
  symlinkSync('/Applications', output + '/Applications')
  run('hdiutil','create','-quiet','-ov','-format','UDZO','-fs','HFS+','-volname','任务',
    '-srcfolder',output,'dist/Sprig.dmg')
  run('hdiutil','verify','-quiet','dist/Sprig.dmg')
}
console.log(dmg ? 'dist/Sprig.dmg built and verified from '+app : app+' built and signed')
