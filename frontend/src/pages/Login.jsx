import { useState, useEffect, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { login } from '../services/auth'
import { useAuth } from '../context/AuthContext'
import LanguageToggle from '../components/LanguageToggle'
import ForgotPasswordModal from '../components/ForgotPasswordModal'
import SupportModal from '../components/SupportModal'
import logoDark from '../assets/logo_t.png'
import logoStruct from '../assets/logo_struct.png'
import logoSwoosh from '../assets/logo_swoosh.png'
import './Login.css'

const VERT = `attribute vec2 a; void main(){ gl_Position = vec4(a, 0.0, 1.0); }`
const FRAG = `
precision highp float;
uniform vec2 u_res; uniform float u_time;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p){ vec2 i=floor(p),f=fract(p);
  float a=hash(i),b=hash(i+vec2(1,0)),c=hash(i+vec2(0,1)),d=hash(i+vec2(1,1));
  vec2 u=f*f*(3.0-2.0*f);
  return mix(a,b,u.x)+(c-a)*u.y*(1.0-u.x)+(d-b)*u.x*u.y; }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<5;i++){ v+=a*noise(p); p*=2.02; a*=0.5; } return v; }
void main(){
  vec2 uv=gl_FragCoord.xy/u_res.xy;
  vec2 p=uv*2.4; p.x*=u_res.x/u_res.y;
  float t=u_time*0.04;
  vec2 q=vec2(fbm(p+vec2(0.0,t)), fbm(p+vec2(4.0,-t)));
  float f=fbm(p+2.5*q);
  float corner=smoothstep(0.1,1.1,distance(uv,vec2(0.15,0.12)));
  float gold=smoothstep(0.75,1.0,f)*(1.0-corner)*0.55;
  vec3 base=vec3(0.026,0.026,0.032);
  vec3 bronze=vec3(0.72,0.54,0.27);
  vec3 col=base+bronze*gold*0.45;
  float vig=smoothstep(1.3,0.45,length(uv-0.5));
  col*=0.62+0.38*vig;
  gl_FragColor=vec4(col,1.0);
}`

function useOilShader(canvasRef) {
  useEffect(() => {
    const cv = canvasRef.current
    if (!cv) return
    const gl = cv.getContext('webgl') || cv.getContext('experimental-webgl')
    if (!gl) return
    const compile = (type, src) => {
      const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); return s
    }
    const prog = gl.createProgram()
    gl.attachShader(prog, compile(gl.VERTEX_SHADER, VERT))
    gl.attachShader(prog, compile(gl.FRAGMENT_SHADER, FRAG))
    gl.linkProgram(prog); gl.useProgram(prog)
    const buf = gl.createBuffer()
    gl.bindBuffer(gl.ARRAY_BUFFER, buf)
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
    const la = gl.getAttribLocation(prog, 'a')
    gl.enableVertexAttribArray(la); gl.vertexAttribPointer(la, 2, gl.FLOAT, false, 0, 0)
    const uRes = gl.getUniformLocation(prog, 'u_res')
    const uTime = gl.getUniformLocation(prog, 'u_time')
    const resize = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2)
      cv.width = window.innerWidth * dpr; cv.height = window.innerHeight * dpr
      gl.viewport(0, 0, cv.width, cv.height)
    }
    resize(); window.addEventListener('resize', resize)
    const t0 = performance.now(); let raf
    const loop = () => {
      const t = (performance.now() - t0) / 1000
      gl.uniform2f(uRes, cv.width, cv.height); gl.uniform1f(uTime, t)
      gl.drawArrays(gl.TRIANGLES, 0, 3); raf = requestAnimationFrame(loop)
    }
    loop()
    return () => { cancelAnimationFrame(raf); window.removeEventListener('resize', resize) }
  }, [canvasRef])
}

const UserIcon = () => (
  <svg viewBox="0 0 24 24" className="ic">
    <circle cx="12" cy="8" r="4" /><path d="M4 20c0-4 4-6 8-6s8 2 8 6" />
  </svg>
)
const LockIcon = () => (
  <svg viewBox="0 0 24 24" className="ic">
    <rect x="5" y="11" width="14" height="9" rx="2" /><path d="M8 11V8a4 4 0 0 1 8 0v3" />
  </svg>
)
const EyeIcon = ({ off }) => (
  <svg viewBox="0 0 24 24" className="ic">
    <path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z" /><circle cx="12" cy="12" r="3" />
    {off && <path d="M3 3l18 18" />}
  </svg>
)

export default function Login() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { setUser } = useAuth()
  const canvasRef = useRef(null)
  useOilShader(canvasRef)

  const [identifier, setIdentifier] = useState('')
  const [password, setPassword] = useState('')
  const [showPw, setShowPw] = useState(false)
  const [touched, setTouched] = useState({})
  const [loading, setLoading] = useState(false)
  const [serverError, setServerError] = useState('')
  const [forgotOpen, setForgotOpen] = useState(false)
  const [help, setHelp] = useState(null)         // «هل تواجه مشكلة؟»: { empno, category }
  const [inactive, setInactive] = useState(false) // الحساب معطّل ← زر «طلب إعادة التفعيل»

  const errId = touched.id && !identifier.trim()
  const errPw = touched.pw && !password

  const onSubmit = async (e) => {
    e.preventDefault()
    setTouched({ id: true, pw: true })
    setServerError('')
    setInactive(false)
    if (!identifier.trim() || !password) return
    setLoading(true)
    try {
      const data = await login(identifier.trim(), password)
      setUser(data.user || { name: identifier.trim() })
      if (data.must_change_password) navigate('/change-password')
      else navigate('/')
    } catch (err) {
      setServerError(err?.response?.data?.message || t('login.error_generic'))
      setInactive(err?.response?.data?.code === 'account_inactive')
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="stage">
      <canvas ref={canvasRef} className="oil-canvas" />
      <div className="oil-scrim" />

      <div className="splash">
        <div className="logo-stack">
          <img className="l-struct" src={logoStruct} alt="" />
          <img className="l-swoosh" src={logoSwoosh} alt="HSEQ" />
          <span className="pen-tip" />
        </div>
      </div>

      <div className="top-lang">
        <LanguageToggle />
      </div>

      <div className="content split">
        <aside className="brand-side">
          <img className="brand-logo" src={logoDark} alt="HSEQ" />
          <span className="gold-line" />
          <div className="pillars">
            {['السلامة', 'الصحة', 'البيئة', 'الجودة'].map((p) => (
              <span className="pillar" key={p}>
                <span className="pdot" />
                {p}
              </span>
            ))}
          </div>
        </aside>

        <span className="divider" />

        <div className="form-side">
          <form className="glass-form" onSubmit={onSubmit} noValidate>
            <h1 className="g-welcome">{t('login.welcome')}</h1>
            <p className="g-welcome-sub">{t('login.welcome_sub')}</p>

            <label className="c-field">
              <span className="c-label">{t('login.empno')}</span>
              <span className={`c-input ${errId ? 'err' : ''}`}>
                <UserIcon />
                <input
                  type="text"
                  inputMode="numeric"
                  value={identifier}
                  placeholder={t('login.empno_ph')}
                  onChange={(e) => setIdentifier(e.target.value)}
                  onBlur={() => setTouched((s) => ({ ...s, id: true }))}
                  autoComplete="username"
                />
              </span>
              {errId && <span className="c-err">✕ {t('login.required')}</span>}
            </label>

            <label className="c-field">
              <span className="c-label">{t('login.password')}</span>
              <span className={`c-input ${errPw ? 'err' : ''}`}>
                <LockIcon />
                <input
                  type={showPw ? 'text' : 'password'}
                  value={password}
                  placeholder={t('login.password_ph')}
                  onChange={(e) => setPassword(e.target.value)}
                  onBlur={() => setTouched((s) => ({ ...s, pw: true }))}
                  autoComplete="current-password"
                />
                <button type="button" className="eye" onClick={() => setShowPw((v) => !v)} aria-label="toggle password">
                  <EyeIcon off={showPw} />
                </button>
              </span>
              {errPw && <span className="c-err">✕ {t('login.required')}</span>}
            </label>

            {serverError && (
              <div className="c-alert">
                {serverError}
                {inactive && (
                  <button type="button" className="c-alert-btn" onClick={() => setHelp({ empno: identifier.trim(), category: 'inactive' })}>
                    {t('login.reactivate')}
                  </button>
                )}
              </div>
            )}

            <button className="c-btn" type="submit" disabled={loading}>
              {loading ? t('login.submitting') : t('login.submit')}
            </button>

            <div className="c-links">
              <button type="button" className="c-link" onClick={() => setForgotOpen(true)}>
                {t('login.forgot')}
              </button>
              <span className="c-link-sep" aria-hidden="true">·</span>
              {/* طلب مساعدة لمدير النظام: للحساب المعطّل أو البريد المتغيّر أو أي مشكلة في الدخول */}
              <button type="button" className="c-link" onClick={() => setHelp({ empno: identifier.trim(), category: '' })}>
                {t('login.trouble')}
              </button>
            </div>

            <div className="c-foot lat">HSEQ · MELLITAH · 2026</div>
          </form>
        </div>
      </div>

      <ForgotPasswordModal open={forgotOpen} onClose={() => setForgotOpen(false)} />
      {help && <SupportModal open empno={help.empno} category={help.category} onClose={() => setHelp(null)} />}
    </div>
  )
}