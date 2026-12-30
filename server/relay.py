import asyncio, socket, sys, time
from contextlib import suppress

host, target = sys.argv[1:3]
tcp = [28900, 28910, 29900, 29901, 6667]
udp = [27900, 27901]

async def forward(reader, writer):
    while data := await reader.read(65536):
        writer.write(data)
        await writer.drain()

async def connection(reader, writer):
    port = writer.get_extra_info('sockname')[1]
    peer = writer.get_extra_info('peername')[0]
    print('TCP', peer, port, flush=True)
    upstream = None
    try:
        remote, upstream = await asyncio.open_connection(target, port)
        tasks = [asyncio.create_task(forward(reader, upstream)), asyncio.create_task(forward(remote, writer))]
        _, pending = await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
        for task in pending: task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)
    except OSError as error:
        print(error, flush=True)
    finally:
        writer.close()
        if upstream: upstream.close()

async def datagrams(port):
    loop = asyncio.get_running_loop()
    listener = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    listener.bind((host, port))
    listener.setblocking(False)
    clients = {}
    async def replies(client, upstream):
        try:
            while True:
                data = await asyncio.wait_for(loop.sock_recv(upstream, 65536), 150)
                await loop.sock_sendto(listener, data, client)
        except (OSError, asyncio.TimeoutError):
            pass
        finally:
            upstream.close()
            clients.pop(client, None)
    while True:
        data, client = await loop.sock_recvfrom(listener, 65536)
        if client not in clients:
            upstream = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            upstream.connect((target, port))
            upstream.setblocking(False)
            clients[client] = upstream
            asyncio.create_task(replies(client, upstream))
            print('UDP', client[0], port, flush=True)
        with suppress(OSError):
            await loop.sock_sendall(clients[client], data)

async def main():
    servers = [await asyncio.start_server(connection,host,port) for port in tcp]
    print('Ready',host,target,flush=True)
    await asyncio.gather(*(datagrams(p) for p in udp),*(s.serve_forever() for s in servers))

asyncio.run(main())
