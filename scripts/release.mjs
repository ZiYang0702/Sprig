import {execFileSync} from 'node:child_process'
import {createHash} from 'node:crypto'
import {readFileSync, writeFileSync} from 'node:fs'
import {sparkle} from './sparkle.mjs'

const run = (command, ...args) => execFileSync(command, args, {encoding:'utf8', stdio:['ignore','pipe','inherit']}).trim()
const config = JSON.parse(readFileSync('scripts/version.json'))
const {version,build,publicKey} = config
if (!/^\d+\.\d+(\.\d+)?$/.test(version) || !Number.isSafeInteger(build) || build < 3) {
  throw Error('Invalid version or build number')
}
const repo = 'ZiYang0702/Sprig'
const tag = 'v' + version
const args = process.argv.slice(2)
const publish = args.length === 1 && args[0] === '--publish'
if (args.length && !publish) throw Error('Expected --publish or no arguments')
const commit = run('git','rev-parse','HEAD')
if (publish) {
  if (run('git','status','--porcelain')) throw Error('Commit changes before publishing')
  const owner = run('gh','api','repos/'+repo,'--jq','.owner.type + "/" + .full_name')
  if (owner !== 'User/' + repo) throw Error('Unexpected repository owner')
  if (run('gh','api','repos/'+repo+'/commits/main','--jq','.sha') !== commit) throw Error('Push main first')
  const latest = run('gh','api','repos/'+repo+'/releases/latest','--jq','.tag_name')
  if (latest !== 'v1.1') {
    const remote = run('gh','api','repos/'+repo+'/contents/scripts/version.json?ref='+latest,'--jq','.content')
    const previous = JSON.parse(Buffer.from(remote, 'base64'))
    if (previous.publicKey !== publicKey || previous.build >= build || previous.version === version) {
      throw Error('Check public key and increase both version and build')
    }
  }
}

run('node','scripts/build.mjs','--dmg')
const account = ['--account','ZiYang0702.Sprig']
if (run(sparkle + '/bin/generate_keys',...account,'-p') !== publicKey) throw Error('Update signing key mismatch')
const sign = (...args) => run(sparkle + '/bin/sign_update',...account,...args)
const file = 'dist/Sprig.dmg'
const xml = 'dist/appcast.xml'
const data = readFileSync(file)
const hash = createHash('sha256').update(data).digest('hex')
writeFileSync(file+'.sha256', hash + '  Sprig.dmg\n')
const signature = sign('-p',file)
sign('--verify',file,signature)
const url = 'https://github.com/' + repo + '/releases/download/' + tag + '/Sprig.dmg'
writeFileSync(xml,`<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>任务</title>
    <sparkle:bundleIdentifier>local.sprig.sprig</sparkle:bundleIdentifier>
    <item>
      <title>任务 ${version}</title>
      <pubDate>${new Date().toUTCString()}</pubDate>
      <sparkle:version>${build}</sparkle:version>
      <sparkle:shortVersionString>${version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <enclosure url="${url}" type="application/octet-stream" length="${data.length}" sparkle:edSignature="${signature}"/>
    </item>
  </channel>
</rss>
`)
sign(xml)
sign('--verify',xml)
if (publish) {
  const notes = readFileSync('releases/' + tag + '.md','utf8')
  const link = run('gh','release','create',tag,file,file+'.sha256',xml,'--repo',repo,'--target',commit,
    '--latest','--title','任务 '+version+' · macOS 通用版','--notes',
    '[**下载「任务」Mac 版**]('+url+')\n\n'+notes+'\n\nSHA-256 `'+hash+'`')
  console.log('Published ' + link)
} else {
  console.log('Signed and verified ' + tag + ' · '+hash)
}
