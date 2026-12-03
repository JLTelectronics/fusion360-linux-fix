# ZPBouw: laat Fusion van buitenaf (vanuit Linux) ontwerpen bouwen, openen en scripts draaien.
# Werkmap: %USERPROFILE%\ZP-bouw (in de Wine-prefix: drive_c/users/<naam>/ZP-bouw). Opdrachten
# zijn bestanden; elk wordt na gebruik verwijderd:
#   BOUW_F3D  regel 1 = Naam: bouwt ZP-bouw\<Naam>\<Naam>.py (functie bouw(app) -> (b, meld))
#             bij het opstarten en exporteert ZP-bouw\<Naam>.f3d
#   OPEN_F3D  regel 1 = Windows-pad naar een .f3d: openen (+ doorrekenen en passend in beeld)
#   RUN.py    Python dat in Fusion wordt uitgevoerd (app, adsk, print); uitvoer in RUN.out
# Log: ZP-bouw\bouw_f3d.log. Alleen lokaal: wie in die map kan schrijven, kan code in Fusion draaien.
import adsk.core, adsk.fusion, traceback, os, sys, importlib, time

REPO = os.path.join(os.environ.get('USERPROFILE', os.path.expanduser('~')), 'ZP-bouw')
OPDRACHT = os.path.join(REPO, 'BOUW_F3D')
LOG = os.path.join(REPO, 'bouw_f3d.log')


def log(t):
    with open(LOG, 'a') as f:
        f.write(time.strftime('%H:%M:%S ') + t + '\n')


OPEN = os.path.join(REPO, 'OPEN_F3D')
RUN = os.path.join(REPO, 'RUN.py')       # los Python-stuk, uitgevoerd in Fusion (uitvoer in RUN.out)   # regel 1 = Windows-pad naar een .f3d


def openen():
    pad = open(OPEN).read().strip()
    os.remove(OPEN)
    app = adsk.core.Application.get()
    try:
        im = app.importManager
        log('openen %s...' % pad)
        im.importToNewDocument(im.createFusionArchiveImportOptions(pad))
        # na importeren rekent Fusion de geometrie niet door: leeg beeld
        adsk.fusion.Design.cast(app.activeProduct).computeAll()
        app.activeViewport.fit()
        log('geopend: %s' % pad)
    except Exception:
        log('FOUT openen\n' + traceback.format_exc())
        # terugval: hetzelfde ontwerp opnieuw opbouwen met het script naast het f3d
        naam = os.path.splitext(os.path.basename(pad))[0]
        try:
            sys.path.insert(0, os.path.join(REPO, naam))
            mod = importlib.import_module(naam)
            importlib.reload(mod)
            b, meld = mod.bouw(app)
            log('geopend (opnieuw gebouwd): ' + meld)
        except Exception:
            log('FOUT bouwen\n' + traceback.format_exc())


def uitvoeren():
    code = open(RUN).read()
    os.remove(RUN)
    uit = []
    g = {'adsk': adsk, 'app': adsk.core.Application.get(), 'print': lambda *a: uit.append(' '.join(map(str, a))), 'os': os}
    try:
        exec(code, g)
    except Exception:
        uit.append('FOUT\n' + traceback.format_exc())
    with open(os.path.join(REPO, 'RUN.out'), 'w') as f:
        f.write('\n'.join(uit) + '\nKLAAR\n')


_handlers = []
EVENT_ID = 'ZPBouwOpenen'


class _OpenHandler(adsk.core.CustomEventHandler):
    def notify(self, args):
        if os.path.exists(OPEN):
            openen()
        if os.path.exists(RUN):
            uitvoeren()


def _wacht_en_open():
    time.sleep(30)
    while True:
        if os.path.exists(OPEN) or os.path.exists(RUN):
            adsk.core.Application.get().fireCustomEvent(EVENT_ID, '')
        time.sleep(5)


def run(context):
    # achtergronddraad kijkt elke 5 s naar OPEN_F3D / RUN.py; het werk zelf
    # gebeurt via een custom event op Fusions hoofddraad
    import threading
    app = adsk.core.Application.get()
    ev = app.registerCustomEvent(EVENT_ID)
    h = _OpenHandler()
    ev.add(h)
    _handlers.append(h)
    threading.Thread(target=_wacht_en_open, daemon=True).start()
    if not os.path.exists(OPDRACHT):
        return
    naam = open(OPDRACHT).read().strip()
    os.remove(OPDRACHT)
    try:
        app = adsk.core.Application.get()
        sys.path.insert(0, os.path.join(REPO, naam))
        mod = importlib.import_module(naam)
        importlib.reload(mod)
        log('bouwen %s...' % naam)
        b, meld = mod.bouw(app)
        log(meld.replace('\n', ' | '))
        design = adsk.fusion.Design.cast(app.activeProduct)
        for body in design.rootComponent.bRepBodies:
            log('body %s: %.1f cm3' % (body.name, body.volume))
        log('tijdlijn: %d stappen' % design.timeline.count)
        for i in range(design.timeline.count):
            it = design.timeline.item(i)
            if it.healthState != adsk.fusion.FeatureHealthStates.HealthyFeatureHealthState:
                log('  waarschuwing stap %d %s: %s' % (i, it.name, it.errorOrWarningMessage))
        uit = os.path.join(REPO, naam + '.f3d')
        opt = design.exportManager.createFusionArchiveExportOptions(uit)
        log('export: %s' % design.exportManager.execute(opt))
    except Exception:
        log('FOUT\n' + traceback.format_exc())
    log('KLAAR')


def stop(context):
    pass
