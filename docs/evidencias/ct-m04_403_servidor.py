# CT-M04: 403 real do Supabase Storage. Cria dois instrutores fictícios (A e B);
# A tenta enviar para a pasta de B. Imprime só status e corpo (nunca tokens).
import json, secrets, urllib.request, urllib.error, datetime
U = 'https://qylkbxxsjsassmszxvjo.supabase.co'
K = 'sb_publishable_La4JToN_sUwjUqa1t8lGTA_s1CT9sg8'

def req(metodo, caminho, corpo=None, token=None, multipart=None):
    h = {'apikey': K}
    if token: h['Authorization'] = 'Bearer ' + token
    dados = None
    if multipart:
        b = '----b' + secrets.token_hex(8)
        nome, conteudo, tipo = multipart
        dados = (f'--{b}\r\nContent-Disposition: form-data; name="arquivo"; filename="{nome}"\r\nContent-Type: {tipo}\r\n\r\n').encode() + conteudo + f'\r\n--{b}--\r\n'.encode()
        h['Content-Type'] = 'multipart/form-data; boundary=' + b
    elif corpo is not None:
        dados = json.dumps(corpo).encode(); h['Content-Type'] = 'application/json'
    r = urllib.request.Request(U + caminho, data=dados, headers=h, method=metodo)
    try:
        with urllib.request.urlopen(r) as resp: return resp.status, json.loads(resp.read() or b'null')
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b'null')

def criar():
    email = f'teste-manual-{secrets.token_hex(4)}@convidado.agendainstrutor.app'
    st, j = req('POST', '/auth/v1/signup', {'email': email, 'password': 'Teste' + secrets.token_hex(8) + '9',
        'data': {'nome': 'Instrutor de teste', 'role': 'instructor', 'consentimento_versao': '2026-10'}})
    assert st == 200, st
    return j['access_token'], j['user']['id']

pdf = b'%PDF-1.4\n%%EOF\n'
ta, ida = criar(); tb, idb = criar()
print('CT-M04 executado em', datetime.datetime.now().strftime('%d/%m/%Y %H:%M'))
print('Usuarios ficticios: A =', ida[:8] + '...', '| B =', idb[:8] + '...')
casos = [
 ('1. A envia para a propria pasta (controle)', ta, f'{ida}/entregas/1_teste.pdf'),
 ('2. A envia para a pasta de B', ta, f'{idb}/entregas/1_invasao.pdf'),
 ('3. Sem token envia para a pasta de B', None, f'{idb}/entregas/2_invasao.pdf'),
 ('4. Token adulterado envia para a propria pasta', ta[:-4] + 'AAAA', f'{ida}/entregas/2_teste.pdf'),
]
for desc, tok, cam in casos:
    st, j = req('POST', '/storage/v1/object/instructor-documents/' + cam, token=tok, multipart=('teste.pdf', pdf, 'application/pdf'))
    if isinstance(j, dict) and 'Key' in j: j = {'Key': j['Key'].replace(ida, '<A>').replace(idb, '<B>'), 'Id': '...'}
    print(f'{desc}\n   HTTP {st} {json.dumps(j, ensure_ascii=False)}')
st, j = req('POST', '/storage/v1/object/list/instructor-documents', {'prefix': f'{idb}/entregas/'}, token=tb)
print('5. B lista a propria pasta depois das tentativas\n   HTTP', st, '| arquivos:', len(j))
