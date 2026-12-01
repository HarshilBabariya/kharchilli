import { useEffect, useRef, useState } from 'react'
import { animate, stagger, utils } from 'animejs'
import { badges } from '../content.js'
import { useCopy } from '../i18n.jsx'
import { onceVisible, reducedMotion, useReveal } from '../hooks/useReveal.js'
import { badgeWall } from '../motion.js'

export default function Rewards() {
  const ref = useReveal('.point, .level, .reward-xp')
  const xp = useRef(null)
  const wall = useRef(null)
  const [picked, setPicked] = useState(null)
  const { t: { rewards } } = useCopy()
  useEffect(() => badgeWall(wall.current), [])
  useEffect(() => {
    const root = xp.current
    const fill = root.querySelector('.xp-fill')
    const num = root.querySelector('.xp-num')
    if (reducedMotion()) { fill.style.width = '66%'; num.textContent = '1,980'; return }
    return onceVisible(root, () => {
      const obj = { n: 0 }
      animate(fill, { width: ['0%', '66%'], duration: 2000, ease: 'outExpo' })
      animate(obj, { n: 1980, duration: 2000, ease: 'outExpo', modifier: utils.round(0), onUpdate: () => { num.textContent = obj.n.toLocaleString('en-IN') } })
      animate(root.querySelectorAll('.xp-star'), { translateY: [0, -14], opacity: [0, 1, 0], scale: [0.5, 1.2], duration: 1400, delay: stagger(120, { start: 600 }), loop: true, ease: 'outQuad' })
    })
  }, [])
  return (
    <section className="section" id="rewards" ref={ref}>
      <div className="section-head">
        <span className="eyebrow">{rewards.eyebrow}</span>
        <h2>{rewards.title}</h2>
        <p>{rewards.lead}</p>
      </div>
      <div className="reward-xp" ref={xp}>
        <div className="xp-head">
          <span>{rewards.level}</span>
          <span><b className="xp-num">0</b> / 3,000 XP</span>
        </div>
        <div className="xp-track"><i className="xp-fill" /></div>
        <div className="xp-stars" aria-hidden="true">{Array.from({ length: 6 }, (_, i) => <i className="xp-star" key={i} style={{ left: `${10 + i * 11}%` }}>⭐</i>)}</div>
      </div>
      <div className="rewards-grid">
        <div className="points-card">
          <h3>{rewards.earning}</h3>
          <ul>
            {rewards.points.map(([v, l]) => <li className="point" key={l}><b>{v}</b><span>{l}</span></li>)}
          </ul>
        </div>
        <div className="ladder">
          <h3>{rewards.ladder}</h3>
          <ol>
            {rewards.levels.map((l, i) => <li className="level" key={l} style={{ '--i': i }}><span>{i + 1}</span>{l}</li>)}
          </ol>
        </div>
      </div>
      <div className="spin-callout">
        <div className="spin-wheel-badge" aria-hidden="true">
          <span className="spin-wheel-ring" />
          <span className="spin-wheel-hub">★</span>
        </div>
        <div className="spin-callout-copy">
          <span className="eyebrow">{rewards.spin.eyebrow}</span>
          <h3>{rewards.spin.title}</h3>
          <p>{rewards.spin.lead}</p>
        </div>
        <ul className="spin-callout-pills">
          {rewards.spin.pills.map((pill) => <li key={pill}>{pill}</li>)}
        </ul>
      </div>
      <div className="wall-head">
        <p className="wall-hint mono">{rewards.hint}</p>
        {picked && <span className="wall-picked" key={picked}>{rewards.badges[picked]}</span>}
      </div>
      <div className="badge-wall" ref={wall}>
        {badges.map((id) => (
          <button
            type="button"
            className={`badge-tile${picked === id ? ' is-selected' : ''}`}
            key={id}
            data-label={rewards.badges[id]}
            aria-label={rewards.badges[id]}
            onClick={() => setPicked(id)}
          >
            <img src={`${import.meta.env.BASE_URL}art/${id}.png`} alt={rewards.badges[id]} loading="lazy" />
          </button>
        ))}
      </div>
    </section>
  )
}
