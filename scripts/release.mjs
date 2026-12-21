import {execFileSync, spawnSync} from 'node:child_process'
import {createHash, verify} from 'node:crypto'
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
const fromActions = args[0] === '--from-actions'
if (fromActions) args.shift()
const secret = process.env.SPARKLE_PRIVATE_KEY?.trim()
delete process.env.SPARKLE_PRIVATE_KEY
const githubToken = process.env.GH_TOKEN
delete process.env.GH_TOKEN
const gh = (...args) => execFileSync('gh',args,{
  encoding:'utf8', env:githubToken ? {...process.env, GH_TOKEN:githubToken} : process.env
}).trim()
const publish = args.length === 1 && args[0] === '--publish'
if (args.length && !publish) throw Error('Expected --publish or no arguments')
const commit = run('git','rev-parse','HEAD')
if (fromActions && (!secret || process.env.GITHUB_REPOSITORY !== repo ||
    process.env.GITHUB_REF !== 'refs/heads/main' || process.env.GITHUB_SHA !== commit ||
    process.env.GITHUB_EVENT_NAME !== 'workflow_dispatch')) {
  throw Error('Expected a signed release job on main with an environment secret')
}
const notes = readFileSync('releases/' + tag + '.md','utf8')
if (publish) {
  if (run('git','status','--porcelain')) throw Error('Commit changes before publishing')
  const owner = gh('api','repos/'+repo,'--jq','.owner.type + "/" + .full_name')
  if (owner !== 'User/' + repo) throw Error('Unexpected repository owner')
  if (gh('api','repos/'+repo+'/commits/main','--jq','.sha') !== commit) throw Error('Push main first')
  const latest = gh('api','repos/'+repo+'/releases/latest','--jq','.tag_name')
  if (latest !== 'v1.1') {
    const remote = gh('api','repos/'+repo+'/contents/scripts/version.json?ref='+encodeURIComponent(latest),'--jq','.content')
    const previous = JSON.parse(Buffer.from(remote, 'base64'))
    if (previous.publicKey !== publicKey || previous.build >= build || previous.version === version) {
      throw Error('Check public key and increase both version and build')
    }
  }
}

if (!fromActions) run('node','scripts/build.mjs','--dmg')
const account = ['--account','ZiYang0702.Sprig']
if (!fromActions && run(sparkle + '/bin/generate_keys',...account,'-p') !== publicKey) throw Error('Update signing key mismatch')
function sign(...args) {
  const tool = sparkle + '/bin/sign_update'
  if (!fromActions) return run(tool,...account,...args)
  const result = spawnSync(tool,['--ed-key-file','-',...args], {input:secret+'\n',encoding:'utf8'})
  if (result.status !== 0) throw Error('Sparkle signing or verification failed')
  return result.stdout.trim()
}
const file = 'dist/Sprig.dmg'
const xml = 'dist/appcast.xml'
const data = readFileSync(file)
const hash = createHash('sha256').update(data).digest('hex')
writeFileSync(file+'.sha256', hash + '  Sprig.dmg\n')
const signature = sign('-p',file)
const x = Buffer.from(publicKey,'base64').toString('base64url')
if (!verify(null,data,{key:{kty:'OKP',crv:'Ed25519',x},format:'jwk'},Buffer.from(signature,'base64'))) {
  throw Error('Signature does not match the app public key')
}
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
  const link = gh('release','create',tag,file,file+'.sha256',xml,'--repo',repo,'--target',commit,
    '--latest','--title','任务 '+version+' · macOS 通用版','--notes',
    '[**下载「任务」Mac 版**]('+url+')\n\n'+notes+'\n\nSHA-256 `'+hash+'`')
  console.log('Published ' + link)
} else {
  console.log('Signed and verified ' + tag + ' · '+hash)
}
