import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

void main() {
  runApp(ChatApp());
}

class ChatApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chat Socket.IO',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late IO.Socket socket;
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _roomNameController = TextEditingController();
  List<Map<String, dynamic>> rooms = [];
  bool isLoading = false;
  bool isConnected = false;

  @override
  void initState() {
    super.initState();
    _connectToServer();
  }

  void _connectToServer() {
    socket = IO.io('http://10.0.2.2:3000', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
    });

    socket.connect();

    socket.onConnect((_) {
      setState(() {
        isConnected = true;
      });
      _getRooms();
      print('Connected to server');
    });

    socket.onDisconnect((_) {
      setState(() {
        isConnected = false;
      });
      print('Disconnected from server');
    });

    socket.on('room_created', (data) {
      if (data['success']) {
        _showSnackBar('¡Sala creada exitosamente!');
        _getRooms();
        _roomNameController.clear();
      } else {
        _showSnackBar('Error al crear la sala: ${data['message']}');
      }
    });

    socket.on('rooms_list', (data) {
      if (data['success']) {
        setState(() {
          rooms = List<Map<String, dynamic>>.from(data['rooms']);
          isLoading = false;
        });
      }
    });

    socket.on('join_room_response', (data) {
      if (data['success']) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatRoom(
              socket: socket,
              roomId: data['room_id'],
              username: data['username'],
            ),
          ),
        );
      } else {
        _showSnackBar('Error al unirse a la sala: ${data['message']}');
      }
    });
  }

  void _getRooms() {
    setState(() {
      isLoading = true;
    });
    socket.emit('get_rooms');
  }

  void _createRoom() {
    if (_roomNameController.text.trim().isEmpty) {
      _showSnackBar('Por favor ingresa un nombre para la sala');
      return;
    }
    socket.emit('create_room', {'room_name': _roomNameController.text.trim()});
  }

  void _joinRoom(String roomId) {
    if (_usernameController.text.trim().isEmpty) {
      _showSnackBar('Por favor ingresa un nombre de usuario');
      return;
    }
    socket.emit('join_room', {
      'room_id': roomId,
      'username': _usernameController.text.trim(),
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Salas de Chat'),
        actions: [IconButton(icon: Icon(Icons.refresh), onPressed: _getRooms)],
      ),
      body: Padding(
        padding: EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Connection Status
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(8.0),
              decoration: BoxDecoration(
                color: isConnected ? Colors.green : Colors.red,
                borderRadius: BorderRadius.circular(4.0),
              ),
              child: Text(
                isConnected
                    ? 'Conectado al servidor'
                    : 'Desconectado del servidor',
                style: TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
            ),
            SizedBox(height: 16),

            // Username Input
            TextField(
              controller: _usernameController,
              decoration: InputDecoration(
                labelText: 'Ingresa tu nombre de usuario',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            SizedBox(height: 16),

            // Create Room Section
            Card(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Crear Nueva Sala',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _roomNameController,
                            decoration: InputDecoration(
                              labelText: 'Nombre de la Sala',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: isConnected ? _createRoom : null,
                          child: Text('Crear'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16),

            // Available Rooms
            Text(
              'Salas Disponibles',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: 8),

            Expanded(
              child: isLoading
                  ? Center(child: CircularProgressIndicator())
                  : rooms.isEmpty
                  ? Center(child: Text('No hay salas disponibles'))
                  : ListView.builder(
                      itemCount: rooms.length,
                      itemBuilder: (context, index) {
                        final room = rooms[index];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(child: Icon(Icons.chat)),
                            title: Text(room['room_name']),
                            subtitle: Text('Usuarios: ${room['user_count']}'),
                            trailing: ElevatedButton(
                              onPressed: isConnected
                                  ? () => _joinRoom(room['room_id'])
                                  : null,
                              child: Text('Unirse'),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    socket.disconnect();
    _usernameController.dispose();
    _roomNameController.dispose();
    super.dispose();
  }
}

class ChatRoom extends StatefulWidget {
  final IO.Socket socket;
  final String roomId;
  final String username;

  ChatRoom({
    required this.socket,
    required this.roomId,
    required this.username,
  });

  @override
  _ChatRoomState createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> messages = [];
  List<String> typingUsers = [];
  bool isTyping = false;

  @override
  void initState() {
    super.initState();
    _setupSocketListeners();
    _getRoomHistory();
  }

  void _setupSocketListeners() {
    // New message received
    widget.socket.on('new_message', (data) {
      setState(() {
        messages.add({
          'username': data['username'],
          'message': data['message'],
          'timestamp': data['timestamp'],
        });
      });
      _scrollToBottom();
    });

    // Room history received
    widget.socket.on('room_history', (data) {
      if (data['success']) {
        setState(() {
          messages = List<Map<String, dynamic>>.from(data['messages']);
        });
        _scrollToBottom();
      }
    });

    // User joined
    widget.socket.on('user_joined', (data) {
      _addSystemMessage('${data['username']} se unió a la sala');
    });

    // User left
    widget.socket.on('user_left', (data) {
      _addSystemMessage('${data['username']} salió de la sala');
    });

    // Leave room response
    widget.socket.on('leave_room_response', (data) {
      if (data['success']) {
        print('Salió de la sala exitosamente: ${data['message']}');
      } else {
        print('Error al salir de la sala: ${data['message']}');
      }
    });

    // Typing indicators
    widget.socket.on('user_typing', (data) {
      setState(() {
        typingUsers = List<String>.from(data['typing_users'] ?? []);
        // Remove current user from typing list
        typingUsers.remove(widget.username);
      });
    });
  }

  void _getRoomHistory() {
    widget.socket.emit('get_room_history', {
      'room_id': widget.roomId,
      'limit': 50,
      'offset': 0,
    });
  }

  void _sendMessage() {
    if (_messageController.text.trim().isEmpty) return;

    widget.socket.emit('send_message', {
      'message': _messageController.text.trim(),
    });

    _messageController.clear();
    _stopTyping();
  }

  void _addSystemMessage(String message) {
    setState(() {
      messages.add({
        'username': 'Sistema',
        'message': message,
        'timestamp': DateTime.now().toIso8601String(),
        'isSystem': true,
      });
    });
    _scrollToBottom();
  }

  void _startTyping() {
    if (!isTyping) {
      isTyping = true;
      widget.socket.emit('typing_start', {});
    }
  }

  void _stopTyping() {
    if (isTyping) {
      isTyping = false;
      widget.socket.emit('typing_stop', {});
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatTime(String timestamp) {
    final dateTime = DateTime.parse(timestamp);
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvoked: (didPop) {
        if (didPop) {
          // Emit leave room when back button is pressed
          widget.socket.emit('leave_room', {'room_id': widget.roomId});
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Sala de Chat'),
              Text(
                '${widget.username} en sala ${widget.roomId}',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.normal),
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            // Messages List
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: EdgeInsets.all(8.0),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final isOwnMessage = message['username'] == widget.username;
                  final isSystemMessage = message['isSystem'] == true;

                  if (isSystemMessage) {
                    return Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 4.0),
                        child: Text(
                          message['message'],
                          style: TextStyle(
                            fontStyle: FontStyle.italic,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    );
                  }

                  return Align(
                    alignment: isOwnMessage
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: EdgeInsets.symmetric(vertical: 2.0),
                      padding: EdgeInsets.all(8.0),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.75,
                      ),
                      decoration: BoxDecoration(
                        color: isOwnMessage
                            ? Colors.blue[100]
                            : Colors.grey[200],
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isOwnMessage)
                            Text(
                              message['username'],
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.0,
                                color: Colors.blue[700],
                              ),
                            ),
                          Text(message['message']),
                          SizedBox(height: 2),
                          Text(
                            _formatTime(message['timestamp']),
                            style: TextStyle(
                              fontSize: 10.0,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Typing Indicator
            if (typingUsers.isNotEmpty)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: Text(
                  '${typingUsers.join(', ')} ${typingUsers.length == 1 ? 'está' : 'están'} escribiendo...',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: Colors.grey[600],
                    fontSize: 12.0,
                  ),
                ),
              ),

            // Message Input
            Container(
              padding: EdgeInsets.all(8.0),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey[300]!)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Escribe un mensaje...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25.0),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 8.0,
                        ),
                      ),
                      onChanged: (text) {
                        if (text.isNotEmpty) {
                          _startTyping();
                        } else {
                          _stopTyping();
                        }
                      },
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  SizedBox(width: 8.0),
                  FloatingActionButton(
                    mini: true,
                    onPressed: _sendMessage,
                    child: Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _stopTyping();

    // Clean up socket listeners to prevent conflicts when navigating between rooms
    widget.socket.off('new_message');
    widget.socket.off('room_history');
    widget.socket.off('user_joined');
    widget.socket.off('user_left');
    widget.socket.off('leave_room_response');
    widget.socket.off('user_typing');

    // Leave the room when disposing
    widget.socket.emit('leave_room', {'room_id': widget.roomId});

    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
