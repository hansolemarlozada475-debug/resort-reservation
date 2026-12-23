'use client';
import {useEffect} from 'react';
export default function PointerEffects(){useEffect(()=>{
const media=matchMedia('(hover:hover) and (pointer:fine) and (prefers-reduced-motion:no-preference)');
let frame=0;let active:HTMLElement[]=[];
const reset=(el:HTMLElement)=>{el.removeAttribute('data-pointer-active');for(const k of ['--px','--py','--mx','--my'])el.style.removeProperty(k)};
const clear=()=>{cancelAnimationFrame(frame);active.forEach(reset);active=[]};
const move=(e:PointerEvent)=>{if(!media.matches||e.pointerType!=='mouse'){clear();return}if(!(e.target instanceof Element))return;const target=e.target,x=e.clientX,y=e.clientY;cancelAnimationFrame(frame);frame=requestAnimationFrame(()=>{const next=[target.closest<HTMLElement>('[data-magnetic]'),target.closest<HTMLElement>('[data-interactive-card]'),target.closest<HTMLElement>('[data-interactive-hero]')].filter((v):v is HTMLElement=>v!==null);active.filter(el=>!next.includes(el)).forEach(reset);active=next;for(const el of active){const r=el.getBoundingClientRect();if(!r.width||!r.height)continue;const a=Math.max(0,Math.min(1,(x-r.left)/r.width)),b=Math.max(0,Math.min(1,(y-r.top)/r.height));el.style.setProperty('--px',a*100+'%');el.style.setProperty('--py',b*100+'%');el.style.setProperty('--mx',(a-.5)*8+'px');el.style.setProperty('--my',(b-.5)*8+'px');el.setAttribute('data-pointer-active','')}})};
const leave=(e:PointerEvent)=>{if(!e.relatedTarget)clear()};
document.addEventListener('pointermove',move,{passive:true});document.addEventListener('pointerout',leave,{passive:true});window.addEventListener('blur',clear);window.addEventListener('scroll',clear,{capture:true,passive:true});media.addEventListener('change',clear);return()=>{clear();document.removeEventListener('pointermove',move);document.removeEventListener('pointerout',leave);window.removeEventListener('blur',clear);window.removeEventListener('scroll',clear,true);media.removeEventListener('change',clear)}
},[]);return null}