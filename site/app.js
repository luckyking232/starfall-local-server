"use strict";
const data = JSON.parse(document.getElementById("progress-data").textContent);
const labels = {planned:"未开始",in_progress:"开发中",review:"待评审",automated_verified:"自动验证通过",device_verified:"实机范围已验",blocked:"受阻"};
const areas = {foundation:"协作底座",access:"原客户端接入",gameplay:"游戏系统"};
let area = "all", query = "";
const element = (tag, text, className) => { const node = document.createElement(tag); if (text !== undefined) node.textContent = text; if (className) node.className = className; return node; };
const link = (text, url) => { const node = element("a",text); node.href=url; node.rel="noopener noreferrer"; return node; };
const repo=data.project.repository;
document.getElementById("repository").href=repo;
document.getElementById("contribute").href=repo+"/blob/main/CONTRIBUTING.md";
document.getElementById("download").href=repo+"/actions/workflows/ci.yml";
if(data.build.run_url){const run=document.getElementById("run");run.href=data.build.run_url;run.hidden=false;}
const stats=[
 [data.features.filter(f=>f.area==="foundation").length,"协作底座工作项"],
 [data.features.filter(f=>["automated_verified","device_verified"].includes(f.status)).length,"有验证依据的工作项"],
 [data.features.filter(f=>["in_progress","review"].includes(f.status)).length,"开发 / 评审中"],
 [data.features.filter(f=>f.status==="blocked").length,"明确记录的阻塞"]
];
for(const [value,label] of stats){const stat=element("div",undefined,"stat");stat.append(element("strong",String(value)),element("span",label));document.getElementById("stats").append(stat);}
function render(){
 const list=document.getElementById("feature-list");list.replaceChildren();
 const shown=data.features.filter(f=>(area==="all"||f.area===area)&&`${f.id} ${f.title} ${f.owner||""} ${f.blocker} ${f.summary||""}`.toLowerCase().includes(query));
 document.getElementById("empty").hidden=shown.length!==0;
 for(const f of shown){
  const row=element("article",undefined,"feature"), content=element("div"), links=element("div",undefined,"links");
  content.append(element("h3",f.title),element("p",f.summary||areas[f.area]));
  if(f.blocker)content.append(element("p","阻塞 · "+f.blocker));
  if(f.issue)links.append(link("任务 ↗",f.issue));if(f.pull_request)links.append(link("PR ↗",f.pull_request));
  f.evidence.forEach((url,i)=>links.append(link(`证据 ${i+1} ↗`,url)));
  content.append(links);row.append(element("div",f.id,"feature-id"),content,element("span",labels[f.status],"status "+f.status),element("span",f.owner||"待认领","owner"));list.append(row);
 }
}
document.querySelectorAll("[data-area]").forEach(button=>button.addEventListener("click",()=>{area=button.dataset.area;document.querySelectorAll("[data-area]").forEach(item=>item.classList.toggle("active",item===button));render();}));
document.getElementById("search").addEventListener("input",event=>{query=event.target.value.trim().toLowerCase();render();});
render();
