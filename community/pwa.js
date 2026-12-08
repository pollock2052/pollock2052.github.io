const installButton = document.getElementById('installMuster');
const installHelp = document.getElementById('installHelp');
const standalone = window.matchMedia('(display-mode: standalone)');
let installPrompt;
function updateInstallButton() {
 if (installButton) installButton.hidden = standalone.matches || navigator.standalone === true;
}
updateInstallButton();
standalone.addEventListener('change',updateInstallButton);
window.addEventListener('beforeinstallprompt',event=>{
 if (!installButton) return;
 event.preventDefault();
 installPrompt = event;
});
window.addEventListener('appinstalled',()=>{
 installPrompt = null;
 if (installButton) installButton.hidden = true;
});
installButton?.addEventListener('click',async ()=>{
 if (installPrompt) {
  const prompt = installPrompt;
  installPrompt = null;
  try {
   await prompt.prompt();
   return;
  } catch {
   installHelp.showModal();
   return;
  }
 }
 installHelp.showModal();
});
if ('serviceWorker' in navigator) {
 navigator.serviceWorker.register('/community/sw.js').catch(error=>console.warn('Muster Ground offline page could not be enabled.',error));
}
