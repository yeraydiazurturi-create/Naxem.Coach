/* Nexum · i18n ligero. Los textos del código están en español (idioma por defecto);
   se sustituyen en el DOM según el idioma del dispositivo o el elegido por el usuario.
   Diccionario: i18n-dict.js (clave = texto español). Si falta un texto, se muestra en español. */
(function(){
var RTL={ar:1,ur:1},D=(window.NX_DICT||{}).strings||{},sup=((window.NX_DICT||{})._meta||{}).langs||["es"];
function pick(){var s;try{s=localStorage.getItem("nx_lang")}catch(e){}
 var c=s?[s]:(navigator.languages&&navigator.languages.length?navigator.languages:[navigator.language||"es"]);
 for(var i=0;i<c.length;i++){var b=String(c[i]).toLowerCase().split("-")[0];if(sup.indexOf(b)>-1)return b}
 return "es"}
var lang=pick();
function tr(s){if(lang==="es"||s==null)return s;var m=String(s).match(/^(\s*)([\s\S]*?)(\s*)$/),e=D[m[2]];return e&&e[lang]?m[1]+e[lang]+m[3]:s}
window.t=tr;
window.nxEm=function(s){var r=tr(s),w=r.split(" ");if(w.length<2)return r;var n=lang==="es"?2:1;return w.slice(0,-n).join(" ")+" <em>"+w.slice(-n).join(" ")+"</em>"};
window.nxLang=function(l){if(l==null)return lang;try{l==="auto"?localStorage.removeItem("nx_lang"):localStorage.setItem("nx_lang",l)}catch(e){}location.reload()};
window.nxLangs=sup.slice();
window.nxLangCard=function(){var N=(window.NX_DICT||{})._meta.names||{},cur=null;try{cur=localStorage.getItem("nx_lang")}catch(e){}
 return '<div class="card"><b>Idioma</b><div style="margin:10px 0 0"><select aria-label="Idioma" onchange="nxLang(this.value)" style="width:100%"><option value="auto"'+(cur?"":" selected")+'>Automático (dispositivo)</option>'+sup.map(function(l){return '<option value="'+l+'"'+(cur===l?" selected":"")+'>'+(N[l]||l)+'</option>'}).join("")+'</select></div></div>'};
var de=document.documentElement;de.lang=lang;de.dir=RTL[lang]?"rtl":"ltr";
if(lang==="es")return;
var AT=["placeholder","title","aria-label","alt"];
function node(n){if(n.nodeType===3){var p=n.parentNode;if(p&&/^(SCRIPT|STYLE|TEXTAREA)$/.test(p.nodeName))return;var v=tr(n.nodeValue);if(v!==n.nodeValue)n.nodeValue=v}
 else if(n.nodeType===1){if(/^(SCRIPT|STYLE)$/.test(n.nodeName))return;AT.forEach(function(a){var v=n.getAttribute(a);if(v){var w=tr(v);if(w!==v)n.setAttribute(a,w)}});
  for(var c=n.firstChild;c;c=c.nextSibling)node(c)}}
var busy=0,mo=new MutationObserver(function(ms){if(busy)return;busy=1;ms.forEach(function(m){if(m.type==="characterData")node(m.target);else m.addedNodes.forEach(node)});busy=0});
function go(){node(document.body);mo.observe(document.body,{childList:true,subtree:true,characterData:true})}
document.body?go():document.addEventListener("DOMContentLoaded",go);
})();
