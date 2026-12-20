function tabs(id,items,render){
 const list=items.map((s,i)=>{let b=document.createElement('button');b.textContent=s;el(id).append(b);b.onclick=()=>{list.forEach(x=>x.setAttribute("aria-pressed",x===b));render(i)};return b});
 list[0].click();
}
function grid(id,header,rows){
 const cells=(a,k)=>'<tr>'+a.map(x=>'<'+k+'>'+x+'</'+k+'>').join('')+'</tr>';
 el(id).innerHTML='<div class="scroll"><table><thead>'+cells(header,'th')+'</thead><tbody>'+rows.map(a=>cells(a,'td')).join('')+'</tbody></table></div>';
}
function img(id,k){const b=el(id);b.classList.toggle('nofx',!art[k]);if(art[k])b.src=art[k]}
if(clip){
 const v=document.createElement('video');v.controls=true;v.playsInline=true;v.preload='metadata';v.src=clip;if(art.cover)v.poster=art.cover;el('media').append(v);
 const link=document.createElement('a');link.textContent="保存视频";link.download=comp.to+".mp4";link.className="save";link.href=clip;document.querySelector('nav').append(link);
}else{el('cut').hidden=true;el('film').classList.remove("cols")}
