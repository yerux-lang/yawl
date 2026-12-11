# chat

WebSocket routes: `/echo`, and rooms at `/rooms/:room?name=ana` where what one says reaches everyone in the room.
The tests use `websocket.connect` against a real server on a free port.

```sh
yerux test src tests
yerux run src/main.yx -- serve 8000
```

From the console of a page at `http://127.0.0.1:8000`:

```js
const room = new WebSocket('ws://127.0.0.1:8000/rooms/yard?name=ana')
room.onmessage = e => console.log(e.data)
room.send('hello')
```
