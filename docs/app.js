"use strict";
const $=id=>document.getElementById(id);
const grid=$("grid"), empty=$("empty"), hint=$("hint"), sheet=$("sheet"), body=$("sheetBody"), saveButton=$("save"), closeButton=$("close"), errorBox=$("sheetError");
const palette=["purple","pink","green","gold","blue"];
let bubbles=[], db=null, working=false, mode="", capture=null, activeDictation=null, urls=[], toastTimer, drag=null, ignoreClick=0;
const dateFormat=new Intl.DateTimeFormat(undefined,{dateStyle:"medium",timeStyle:"short"});
const stickerDate=new Intl.DateTimeFormat(undefined,{day:"numeric",month:"short"});
const olderStickerDate=new Intl.DateTimeFormat(undefined,{day:"numeric",month:"short",year:"2-digit"});
function dateSticker(created){
  const date=new Date(created);if(!Number.isFinite(date.getTime()))return null;
  const label=element("time","bubble-sticker");
  label.dateTime=date.toISOString();label.title=dateFormat.format(date);label.setAttribute("aria-hidden","true");
  const paw=element("span","sticker-paw","🐾");
  label.append(paw,element("span","sticker-date",(date.getFullYear()===new Date().getFullYear()?stickerDate:olderStickerDate).format(date)));
  return label;
}
const duration=n=>Math.floor(n/60)+":"+String(Math.floor(n%60)).padStart(2,"0");
const element=(tag,cls,text)=>{const a=document.createElement(tag);if(cls)a.className=cls;if(text!==undefined)a.textContent=text;return a;};
const makeButton=(cls,text,action)=>{const b=element("button",cls,text);b.type="button";b.addEventListener("click",action);return b;};
function wave(){const w=element("span","wave");w.setAttribute("aria-hidden","true");[10,20,31,16,27,13,22].forEach(h=>{const i=element("i");i.style.setProperty("--h",h+"px");w.append(i);});return w;}
function showToast(message){$("toast").textContent=message;$("toast").hidden=false;clearTimeout(toastTimer);toastTimer=setTimeout(()=>$("toast").hidden=true,2400);}
function warn(message){$("storageNotice").textContent=message;$("storageNotice").hidden=false;}
function showError(message){errorBox.textContent=message;errorBox.hidden=false;}
function clearError(){errorBox.hidden=true;errorBox.textContent="";}
function openDB(){return new Promise((resolve,reject)=>{const r=indexedDB.open("bubblebubble-web",1);r.onupgradeneeded=()=>r.result.createObjectStore("board");r.onsuccess=()=>resolve(r.result);r.onerror=()=>reject(r.error);r.onblocked=()=>reject(new Error("Blocked database"));});}
function readBoard(){return new Promise((resolve,reject)=>{const tx=db.transaction("board","readonly"),r=tx.objectStore("board").get("bubbles");r.onsuccess=()=>resolve(Array.isArray(r.result)?r.result:[]);r.onerror=()=>reject(r.error);});}
function persist(next){if(!db)return Promise.resolve();return new Promise((resolve,reject)=>{const tx=db.transaction("board","readwrite");tx.objectStore("board").put(next,"bubbles");tx.oncomplete=resolve;tx.onerror=()=>reject(tx.error);tx.onabort=()=>reject(tx.error||new Error("Aborted"));});}
async function update(next){if(working)return false;working=true;try{await persist(next);bubbles=next;render();return true;}catch(e){if(sheet.open)showError("Couldn’t update your board. Your changes haven’t been saved; try again.");else showToast("Couldn’t move bubbles. Try again.");return false;}finally{working=false;}}
function makeBubble(fields){return {id:crypto.randomUUID?.()||Date.now()+"-"+Math.random(),created:Date.now(),color:palette[Math.floor(Math.random()*palette.length)],...fields};}
function boardDensity(n){return n<=1?"single":n===2?"pair":n<=6?"few":n<=12?"many":"packed";}
function render(){empty.hidden=bubbles.length!==0;hint.hidden=bubbles.length<2;grid.dataset.density=boardDensity(bubbles.length);grid.replaceChildren();for(const b of bubbles){const tile=element("button","bubble "+(palette.includes(b.color)?b.color:"purple")+(b.audio?" voice":""));tile.type="button";tile.dataset.id=b.id;
  if(b.audio){tile.append(wave(),element("span","",duration(b.duration)));tile.setAttribute("aria-label","Voice bubble, "+duration(b.duration));}
  else {tile.append(element("span","thought",b.text));tile.setAttribute("aria-label",b.text);}
  const sticker=dateSticker(b.created);if(sticker){tile.append(sticker);tile.setAttribute("aria-label",(b.audio?"Voice bubble, "+duration(b.duration):b.text)+", created "+sticker.title);}
  tile.addEventListener("click",()=>{if(Date.now()<ignoreClick)return;openDetail(b.id);});
  tile.addEventListener("pointerdown",e=>startDrag(e,tile));tile.addEventListener("pointermove",moveDrag);tile.addEventListener("pointerup",endDrag);tile.addEventListener("pointercancel",cancelDrag);tile.addEventListener("lostpointercapture",cancelDrag);grid.append(tile);
}}
async function swap(first,second){if(first===second)return;const next=[...bubbles],a=next.findIndex(b=>b.id===first),b=next.findIndex(b=>b.id===second);if(a<0||b<0)return;[next[a],next[b]]=[next[b],next[a]];if(await update(next))showToast("Bubbles swapped");}
function startDrag(e,tile){if(e.button!==0||drag||working)return;drag={pointer:e.pointerId,x:e.clientX,y:e.clientY,tile,ghost:null,target:null,id:tile.dataset.id};}
function moveDrag(e){if(!drag||drag.pointer!==e.pointerId)return;const d=drag;if(!d.ghost){if(Math.hypot(e.clientX-d.x,e.clientY-d.y)<10)return;if(bubbles.length<2)return;d.tile.setPointerCapture(e.pointerId);d.ghost=d.tile.cloneNode(true);d.ghost.classList.add("ghost");d.ghost.style.width=d.tile.offsetWidth+"px";d.ghost.setAttribute("aria-hidden","true");d.ghost.tabIndex=-1;document.body.append(d.ghost);d.tile.classList.add("dragging");}
  e.preventDefault();d.ghost.style.left=e.clientX+"px";d.ghost.style.top=e.clientY+"px";
  const target=document.elementFromPoint(e.clientX,e.clientY)?.closest(".bubble:not(.ghost)");if(d.target!==target){d.target?.classList.remove("target");d.target=target!==d.tile?target:null;d.target?.classList.add("target");}
  if(e.clientY<65)window.scrollBy(0,-12);else if(e.clientY>innerHeight-115)window.scrollBy(0,12);
}
function clearDrag(){if(!drag)return null;const d=drag;drag=null;d.target?.classList.remove("target");d.tile.classList.remove("dragging");d.ghost?.remove();if(d.tile.hasPointerCapture?.(d.pointer))d.tile.releasePointerCapture(d.pointer);return d;}
function endDrag(e){if(!drag||drag.pointer!==e.pointerId)return;const d=clearDrag();if(d.ghost){ignoreClick=Date.now()+350;e.preventDefault();if(d.target)swap(d.id,d.target.dataset.id);}}
function cancelDrag(e){if(drag&&(!e||drag.pointer===e.pointerId))clearDrag();}
document.addEventListener("pointerup",e=>{if(drag)endDrag(e);});document.addEventListener("pointercancel",cancelDrag);
function resetSheet(){for(const a of body.querySelectorAll("audio"))a.pause();for(const url of urls)URL.revokeObjectURL(url);urls=[];body.replaceChildren();clearError();}
function openSheet(title,kind,closeText,saveText){const alreadyOpen=sheet.open;resetSheet();mode=kind;$("sheetTitle").textContent=title;closeButton.textContent=closeText;saveButton.hidden=!saveText;saveButton.textContent=saveText||"Save";saveButton.disabled=false;saveButton.onclick=null;if(!alreadyOpen)sheet.showModal();}
function closeSheet(){if(working)return;stopCapture(true);stopDictation(true);sheet.close();}
sheet.addEventListener("close",()=>{stopCapture(true);stopDictation(true);resetSheet();mode="";});
sheet.addEventListener("cancel",e=>{e.preventDefault();closeSheet();});
closeButton.addEventListener("click",closeSheet);
function openWrite(){openSheet("New bubble","write","Cancel","Save");const input=element("textarea","note-input");input.setAttribute("aria-label","What’s on your mind?");input.placeholder="What’s on your mind?";body.append(input);saveButton.disabled=true;input.addEventListener("input",()=>saveButton.disabled=!input.value.trim());saveButton.onclick=async()=>{const thought=input.value.trim();if(!thought||working)return;saveButton.disabled=true;if(await update([makeBubble({text:thought}),...bubbles])){closeSheet();showToast("Bubble saved");}else saveButton.disabled=false;};input.focus();}
function audioPlayer(blob,cls){const a=element("audio",cls);a.controls=true;a.preload="metadata";const u=URL.createObjectURL(blob);urls.push(u);a.src=u;a.addEventListener("error",()=>showError("This recording couldn’t be played on this device."));return a;}
function openDetail(id){const b=bubbles.find(x=>x.id===id);if(!b)return;openSheet(b.audio?"Voice bubble":"Thought bubble","detail","Done",null);body.append(element("p","date",dateFormat.format(b.created)));if(b.audio)body.append(audioPlayer(b.audio,"detail-audio"));else body.append(element("p","detail-text",b.text));const actions=element("div","detail-actions");const i=bubbles.indexOf(b);if(i>0)actions.append(makeButton("secondary","Move earlier",async()=>{await swap(id,bubbles[i-1].id);if(sheet.open)openDetail(id);}));if(i<bubbles.length-1)actions.append(makeButton("secondary","Move later",async()=>{await swap(id,bubbles[i+1].id);if(sheet.open)openDetail(id);}));
const del=makeButton("danger","Delete bubble",()=>{actions.replaceChildren(element("p","","Delete this bubble?"));actions.append(makeButton("secondary","Keep",()=>openDetail(id)),makeButton("danger","Delete",async()=>{if(await update(bubbles.filter(x=>x.id!==id))){closeSheet();showToast("Bubble deleted");}}));});actions.append(del);body.append(actions);}
function renderRecord(title,message,action){resetSheet();const wrap=element("div","recording");wrap.append(wave(),element("h2","",title));if(message)wrap.append(element("p","",message));if(action)wrap.append(action);body.append(wrap);return wrap;}
async function beginCapture(){stopCapture(true);saveButton.hidden=true;const c={stream:null,recorder:null,chunks:[],clock:null,start:0,discard:false,finished:false};capture=c;
  if(!navigator.mediaDevices?.getUserMedia||!window.MediaRecorder){renderRecord("Microphone unavailable","Use Safari over HTTPS and allow microphone access to record. You can still type a thought.",makeButton("secondary","Try again",beginCapture));return;}
  renderRecord("Opening microphone…","Allow microphone access when Safari asks.");
  try{const stream=await navigator.mediaDevices.getUserMedia({audio:true});if(c.discard||capture!==c||mode!=="record"){stream.getTracks().forEach(t=>t.stop());return;}c.stream=stream;
    const types=["audio/mp4","audio/webm;codecs=opus","audio/webm","audio/ogg;codecs=opus"];const format=types.find(t=>MediaRecorder.isTypeSupported?.(t));c.recorder=format?new MediaRecorder(stream,{mimeType:format}):new MediaRecorder(stream);
    c.recorder.ondataavailable=e=>{if(e.data.size)c.chunks.push(e.data);};c.recorder.onerror=()=>{if(capture!==c||c.discard)return;stopCapture(true);renderRecord("Couldn’t record","Check your microphone permissions and try again.",makeButton("secondary","Try again",beginCapture));};
    c.recorder.onstop=()=>{clearInterval(c.clock);stream.getTracks().forEach(t=>t.stop());if(c.discard||capture!==c||mode!=="record")return;const elapsed=Math.max(.1,(c.stopped-c.start)/1000);const blob=new Blob(c.chunks,{type:c.recorder.mimeType||c.chunks[0]?.type||"audio/mp4"});if(!blob.size){renderRecord("No audio recorded","Try recording again.",makeButton("secondary","Try again",beginCapture));return;}c.finished=true;const w=renderRecord("Ready to save",duration(elapsed));w.append(audioPlayer(blob));w.append(makeButton("secondary","Record again",beginCapture));saveButton.hidden=false;saveButton.disabled=false;saveButton.onclick=async()=>{if(working)return;saveButton.disabled=true;if(await update([makeBubble({audio:blob,duration:elapsed}),...bubbles])){closeSheet();showToast("Voice bubble saved");}else saveButton.disabled=false;};};
    c.recorder.start();c.start=Date.now();const w=renderRecord("Recording",null);const status=element("p","status","● Recording");const timer=element("div","timer","0:00");w.append(status,timer,makeButton("primary","Stop recording",()=>stopCapture(false)));c.clock=setInterval(()=>timer.textContent=duration((Date.now()-c.start)/1000),250);
  }catch(e){if(c.discard||capture!==c)return;c.stream?.getTracks().forEach(t=>t.stop());renderRecord("Microphone access needed","Allow microphone access for this website in Safari, then try again.",makeButton("secondary","Try again",beginCapture));}}
function stopCapture(discard){const c=capture;if(!c)return;if(discard){c.discard=true;capture=null;}clearInterval(c.clock);if(c.recorder&&c.recorder.state!=="inactive"){c.stopped=Date.now();try{c.recorder.stop();}catch(e){c.stream?.getTracks().forEach(t=>t.stop());}}if(discard||!c.recorder)c.stream?.getTracks().forEach(t=>t.stop());}
function openRecord(){openSheet("Voice bubble","record","Discard",null);beginCapture();}
document.addEventListener("visibilitychange",()=>{if(document.hidden&&capture?.recorder?.state==="recording")stopCapture(false);if(document.hidden&&activeDictation)stopDictation(false);});
function stopDictation(discard){
  const session=activeDictation;if(!session)return;
  if(discard){activeDictation=null;session.cancelled=true;clearTimeout(session.finishTimer);try{session.recognition.abort();}catch(e){}return;}
  if(session.stopping)return;session.stopping=true;session.status.textContent="Finishing your thought…";session.stop.disabled=true;
  try{session.recognition.stop();}catch(e){session.finish();}
  if(activeDictation===session)session.finishTimer=setTimeout(()=>{if(activeDictation===session){session.finish();try{session.recognition.abort();}catch(e){}}},4500);
}
function openDictation(){
  openSheet("Voice to text","dictation","Cancel","Save");
  const wrap=element("div","dictation-tools"), input=element("textarea","note-input");
  input.setAttribute("aria-label","Your transcribed thought");input.placeholder="Your words will appear here…";
  const controls=element("div","dictation-controls"), language=element("label","dictation-language","Language");
  const picker=element("select","");picker.setAttribute("aria-label","Dictation language");
  const locale=navigator.language||"en-US";
  const languages=[["en-US","English (US)"],["en-GB","English (UK)"],["de-DE","Deutsch"],["zh-CN","中文 (普通话)"],["zh-TW","中文 (台灣)"],["es-ES","Español"],["fr-FR","Français"],["it-IT","Italiano"],["ja-JP","日本語"],["ko-KR","한국어"]];
  if(!languages.some(l=>l[0]===locale))languages.unshift([locale,"Device language ("+locale+")"]);
  for(const [code,label] of languages){const opt=element("option","",label);opt.value=code;picker.append(opt);}picker.value=locale;
  language.append(picker);
  const status=element("p","dictation-status","Tap Start and speak naturally.");status.setAttribute("role","status");status.setAttribute("aria-live","polite");
  const privacy=element("p","privacy-note","Speech recognition uses your browser or device’s speech service, which may process speech online. Only the text you save is kept on your board.");
  const Recognition=window.SpeechRecognition||window.webkitSpeechRecognition;
  let start,stop;
  function refresh(){saveButton.disabled=Boolean(activeDictation)||!input.value.trim();}
  function startListening(){
    if(!Recognition||activeDictation||mode!=="dictation")return;
    clearError();let recognition;try{recognition=new Recognition();}catch(e){status.textContent="Dictation is unavailable. Use the microphone on your iPad keyboard instead.";input.focus();return;}
    const baseline=input.value.trimEnd(), session={recognition,cancelled:false,stopping:false,status,stop,errorText:null,finishTimer:null};
    const valid=()=>activeDictation===session&&!session.cancelled&&mode==="dictation"&&sheet.open;
    session.finish=()=>{if(!valid())return;activeDictation=null;clearTimeout(session.finishTimer);input.readOnly=false;picker.disabled=false;start.hidden=false;stop.hidden=true;stop.disabled=false;status.textContent=session.errorText||(input.value.trim()?"Check or edit your words, then tap Save.":"No words were recognised. Try speaking again.");refresh();};
    activeDictation=session;picker.disabled=true;input.readOnly=true;start.hidden=true;stop.hidden=false;stop.disabled=false;status.textContent="Starting microphone…";refresh();
    recognition.lang=picker.value;recognition.continuous=true;recognition.interimResults=true;
    recognition.onstart=()=>{if(valid())status.textContent="Listening… tap Stop when you’re done.";};
    recognition.onresult=e=>{if(!valid())return;const parts=[];for(let i=0;i<e.results.length;i++){const text=e.results[i][0]?.transcript?.trim();if(text)parts.push(text);}const words=parts.join(" ");input.value=baseline+(baseline&&words?" ":"")+words;};
    recognition.onerror=e=>{if(!valid())return;const messages={"not-allowed":"Allow microphone and speech recognition in Safari settings, or use the keyboard microphone.","service-not-allowed":"Speech recognition is disabled. Check Siri and Dictation in Settings, or use the keyboard microphone.","network":"The speech service couldn’t connect. Try again or use the keyboard microphone.","no-speech":"No speech was picked up. Try again.","audio-capture":"Couldn’t open the microphone. Check Safari permissions."};session.errorText=messages[e.error]||"Dictation stopped. You can edit the text or retry.";session.finish();try{recognition.abort();}catch(err){}};
    recognition.onend=()=>session.finish();
    try{recognition.start();}catch(e){session.errorText="Couldn’t start dictation. Try your iPad keyboard microphone.";session.finish();}
  }
  start=makeButton("primary","Start dictation",startListening);
  stop=makeButton("danger","Stop dictation",()=>stopDictation(false));stop.hidden=true;
  controls.append(start,stop);wrap.append(language,input,status,controls,privacy);body.append(wrap);
  if(!Recognition){start.hidden=true;language.hidden=true;privacy.hidden=true;status.textContent="This browser doesn’t support built-in speech recognition. Tap the text box and use your iPad keyboard’s microphone to dictate.";controls.append(makeButton("secondary","Open keyboard",()=>input.focus()));}
  input.addEventListener("input",refresh);refresh();
  saveButton.onclick=async()=>{if(activeDictation||working)return;const thought=input.value.trim();if(!thought)return;saveButton.disabled=true;if(await update([makeBubble({text:thought,source:"dictation"}),...bubbles])){closeSheet();showToast("Thought saved");}else refresh();};
}
$("write").addEventListener("click",openWrite);$("record").addEventListener("click",openRecord);$("dictate").addEventListener("click",openDictation);
(async()=>{try{db=await openDB();bubbles=await readBoard();}catch(e){db?.close();db=null;warn("Storage is unavailable. Bubbles will only last until you close this page.");}render();})();

