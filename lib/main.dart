import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NhacViecApp());
}

class NhacViecApp extends StatelessWidget {
  const NhacViecApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nhắc Việc Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        cardTheme: const CardThemeData(
          elevation: 0,
          color: Colors.white,
          margin: EdgeInsets.zero,
        ),
      ),
      home: const HomePage(),
    );
  }
}

enum ReminderType { bell, email, notification }

String reminderTypeLabel(ReminderType type) {
  switch (type) {
    case ReminderType.bell:
      return 'Nhắc bằng chuông';
    case ReminderType.email:
      return 'Nhắc bằng email';
    case ReminderType.notification:
      return 'Nhắc bằng thông báo';
  }
}

IconData reminderTypeIcon(ReminderType type) {
  switch (type) {
    case ReminderType.bell:
      return Icons.notifications_active_rounded;
    case ReminderType.email:
      return Icons.email_rounded;
    case ReminderType.notification:
      return Icons.notifications_rounded;
  }
}

Color reminderTypeColor(ReminderType type) {
  switch (type) {
    case ReminderType.bell:
      return const Color(0xFFE65100);
    case ReminderType.email:
      return const Color(0xFF6A1B9A);
    case ReminderType.notification:
      return const Color(0xFF1565C0);
  }
}

class Task {
  Task({
    required this.id,
    required this.title,
    required this.dateTime,
    required this.location,
    required this.reminderEnabled,
    required this.reminderType,
    this.email = '',
    this.notes = '',
    this.isDone = false,
    this.hasShownReminder = false,
  });

  final String id;
  final String title;
  final DateTime dateTime;
  final String location;
  final bool reminderEnabled;
  final ReminderType reminderType;
  final String email;
  final String notes;
  bool isDone;
  bool hasShownReminder;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'dateTime': dateTime.toIso8601String(),
      'location': location,
      'reminderEnabled': reminderEnabled,
      'reminderType': reminderType.name,
      'email': email,
      'notes': notes,
      'isDone': isDone,
      'hasShownReminder': hasShownReminder,
    };
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String,
      title: json['title'] as String,
      dateTime: DateTime.parse(json['dateTime'] as String),
      location: json['location'] as String,
      reminderEnabled: json['reminderEnabled'] as bool,
      reminderType: ReminderType.values.firstWhere(
            (e) => e.name == json['reminderType'],
        orElse: () => ReminderType.notification,
      ),
      email: (json['email'] ?? '') as String,
      notes: (json['notes'] ?? '') as String,
      isDone: (json['isDone'] ?? false) as bool,
      hasShownReminder: (json['hasShownReminder'] ?? false) as bool,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();
  List<Task> _tasks = [];
  int _filterIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadTasks();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() {});
      _checkReminders();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList('tasks') ?? [];
    final loaded = rawList
        .map((e) => Task.fromJson(jsonDecode(e) as Map<String, dynamic>))
        .toList();
    loaded.sort(_sortLogic);

    if (!mounted) return;
    setState(() {
      _tasks = loaded;
    });

    _checkReminders();
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = _tasks.map((e) => jsonEncode(e.toJson())).toList();
    await prefs.setStringList('tasks', rawList);
  }

  int _sortLogic(Task a, Task b) {
    if (a.isDone != b.isDone) {
      return a.isDone ? 1 : -1;
    }
    return a.dateTime.compareTo(b.dateTime);
  }

  Future<void> _checkReminders() async {
    final now = DateTime.now();
    Task? dueTask;

    for (final task in _tasks) {
      final minutes = task.dateTime.difference(now).inMinutes;
      if (!task.isDone &&
          task.reminderEnabled &&
          !task.hasShownReminder &&
          minutes <= 30 &&
          minutes >= 0) {
        dueTask = task;
        break;
      }
    }

    if (dueTask == null || !mounted) return;

    setState(() {
      dueTask!.hasShownReminder = true;
    });
    await _saveTasks();

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          icon: Icon(
            reminderTypeIcon(dueTask!.reminderType),
            color: reminderTypeColor(dueTask.reminderType),
            size: 34,
          ),
          title: Text(reminderTypeLabel(dueTask.reminderType)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Công việc "${dueTask.title}" sắp đến giờ thực hiện.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Thời gian: ${formatDateTime(dueTask.dateTime)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              if (dueTask.reminderType == ReminderType.email &&
                  dueTask.email.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Email nhắc: ${dueTask.email}',
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ],
        );
      },
    );
  }

  List<Task> get _filteredTasks {
    final keyword = _searchController.text.trim().toLowerCase();
    List<Task> data = List.of(_tasks);

    if (_filterIndex == 1) {
      data = data.where((e) => !e.isDone).toList();
    } else if (_filterIndex == 2) {
      data = data.where((e) => e.isDone).toList();
    }

    if (keyword.isEmpty) return data;

    return data.where((task) {
      return task.title.toLowerCase().contains(keyword) ||
          task.location.toLowerCase().contains(keyword) ||
          task.notes.toLowerCase().contains(keyword);
    }).toList();
  }

  List<Task> get _upcomingTasks {
    final now = DateTime.now();
    final data = _tasks.where((e) => !e.isDone && e.dateTime.isAfter(now)).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return data.take(5).toList();
  }

  int get _totalCount => _tasks.length;
  int get _doneCount => _tasks.where((e) => e.isDone).length;
  int get _pendingCount => _tasks.where((e) => !e.isDone).length;

  int get _todayCount {
    final now = DateTime.now();
    return _tasks.where((task) {
      return task.dateTime.year == now.year &&
          task.dateTime.month == now.month &&
          task.dateTime.day == now.day;
    }).length;
  }

  Future<void> _openTaskForm({Task? task}) async {
    final result = await Navigator.push<Task>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormPage(task: task),
      ),
    );

    if (result == null) return;

    setState(() {
      final index = _tasks.indexWhere((e) => e.id == result.id);
      if (index >= 0) {
        _tasks[index] = result;
      } else {
        _tasks.add(result);
      }
      _tasks.sort(_sortLogic);
    });

    await _saveTasks();
  }

  Future<void> _toggleTask(Task task) async {
    setState(() {
      task.isDone = !task.isDone;
      _tasks.sort(_sortLogic);
    });
    await _saveTasks();
  }

  Future<void> _deleteTask(Task task) async {
    setState(() {
      _tasks.removeWhere((e) => e.id == task.id);
    });
    await _saveTasks();
  }

  Widget _buildMainColumn(bool isWide) {
    return Column(
      children: [
        _buildHeader(isWide),
        const SizedBox(height: 16),
        _buildSearchBox(),
        const SizedBox(height: 14),
        _buildFilterBar(),
        const SizedBox(height: 14),
        _buildStatsRow(),
        const SizedBox(height: 16),
        Expanded(
          child: _buildTaskList(),
        ),
      ],
    );
  }

  Widget _buildHeader(bool isWide) {
    return Container(
      padding: EdgeInsets.all(isWide ? 24 : 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF3F51B5),
            Color(0xFF5C6BC0),
            Color(0xFF7E57C2),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.indigo.withOpacity(0.18),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nhắc Việc Pro',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Quản lý công việc gọn gàng, đẹp mắt và dễ demo trên điện thoại lẫn máy tính bảng.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.92),
                    height: 1.35,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: isWide ? 88 : 72,
            height: isWide ? 88 : 72,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              color: Colors.white,
              size: 42,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBox() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Tìm theo tên công việc, địa điểm...',
        prefixIcon: const Icon(Icons.search_rounded),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment<int>(value: 0, label: Text('Tất cả')),
          ButtonSegment<int>(value: 1, label: Text('Chưa xong')),
          ButtonSegment<int>(value: 2, label: Text('Đã xong')),
        ],
        selected: {_filterIndex},
        onSelectionChanged: (value) {
          setState(() {
            _filterIndex = value.first;
          });
        },
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: StatCard(
            title: 'Tổng',
            value: '$_totalCount',
            icon: Icons.sticky_note_2_rounded,
            color: const Color(0xFF3949AB),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatCard(
            title: 'Hôm nay',
            value: '$_todayCount',
            icon: Icons.today_rounded,
            color: const Color(0xFF00897B),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatCard(
            title: 'Xong',
            value: '$_doneCount',
            icon: Icons.verified_rounded,
            color: const Color(0xFF6D4C41),
          ),
        ),
      ],
    );
  }

  Widget _buildTaskList() {
    final tasks = _filteredTasks;

    if (tasks.isEmpty) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              SizedBox(height: 20),
              Icon(
                Icons.inbox_rounded,
                size: 64,
                color: Color(0xFFB0BEC5),
              ),
              SizedBox(height: 14),
              Text(
                'Chưa có công việc phù hợp',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Bấm nút thêm ở góc dưới để tạo công việc mới.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
              SizedBox(height: 40),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 110),
      itemCount: tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final task = tasks[index];
        return TaskCard(
          task: task,
          onToggleDone: () => _toggleTask(task),
          onEdit: () => _openTaskForm(task: task),
          onDelete: () => _deleteTask(task),
        );
      },
    );
  }

  Widget _buildSidePanel() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tổng quan nhanh',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              _infoLine(Icons.pending_actions_rounded, 'Chưa hoàn thành', '$_pendingCount'),
              const SizedBox(height: 10),
              _infoLine(Icons.check_circle_rounded, 'Đã hoàn thành', '$_doneCount'),
              const SizedBox(height: 10),
              _infoLine(Icons.today_rounded, 'Trong hôm nay', '$_todayCount'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sắp đến hạn',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                if (_upcomingTasks.isEmpty)
                  const Text(
                    'Hiện chưa có công việc nào sắp đến.',
                    style: TextStyle(color: Colors.black54),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: _upcomingTasks.length,
                      separatorBuilder: (_, __) => const Divider(height: 18),
                      itemBuilder: (context, index) {
                        final task = _upcomingTasks[index];
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor:
                              reminderTypeColor(task.reminderType).withOpacity(0.12),
                              child: Icon(
                                reminderTypeIcon(task.reminderType),
                                size: 18,
                                color: reminderTypeColor(task.reminderType),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    task.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatDateTime(task.dateTime),
                                    style: const TextStyle(color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoLine(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF5C6BC0)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;

        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openTaskForm(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Thêm công việc'),
          ),
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(isWide ? 24 : 16),
              child: isWide
                  ? Row(
                children: [
                  Expanded(flex: 7, child: _buildMainColumn(true)),
                  const SizedBox(width: 20),
                  Expanded(flex: 4, child: _buildSidePanel()),
                ],
              )
                  : _buildMainColumn(false),
            ),
          ),
        );
      },
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: color.withOpacity(0.12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
  });

  final Task task;
  final VoidCallback onToggleDone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final overdue = !task.isDone && task.dateTime.isBefore(DateTime.now());

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: task.isDone ? 0.75 : 1,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.only(top: 7),
                    decoration: BoxDecoration(
                      color: reminderTypeColor(task.reminderType),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            decoration:
                            task.isDone ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          task.location,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') onEdit();
                      if (value == 'delete') onDelete();
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Sửa'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Xóa'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip(Icons.schedule_rounded, formatDateTime(task.dateTime)),
                  _chip(Icons.place_rounded, task.location),
                  if (task.reminderEnabled)
                    _chip(
                      reminderTypeIcon(task.reminderType),
                      reminderTypeLabel(task.reminderType),
                    ),
                  _chip(
                    task.isDone ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                    task.isDone ? 'Đã hoàn thành' : timeLeftText(task.dateTime),
                  ),
                  if (overdue)
                    _chip(Icons.warning_amber_rounded, 'Đã quá hạn', danger: true),
                ],
              ),
              if (task.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  task.notes,
                  style: const TextStyle(height: 1.4, color: Colors.black87),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: onToggleDone,
                    icon: Icon(
                      task.isDone ? Icons.undo_rounded : Icons.check_rounded,
                    ),
                    label: Text(task.isDone ? 'Hoàn tác' : 'Đánh dấu xong'),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Sửa'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text, {bool danger = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: danger ? const Color(0xFFFFEBEE) : const Color(0xFFF4F6FB),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 17,
            color: danger ? const Color(0xFFC62828) : Colors.black87,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: danger ? const Color(0xFFC62828) : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TaskFormPage extends StatefulWidget {
  const TaskFormPage({super.key, this.task});

  final Task? task;

  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _emailController;
  late final TextEditingController _notesController;

  late DateTime _selectedDateTime;
  late bool _reminderEnabled;
  late ReminderType _reminderType;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _locationController = TextEditingController(text: task?.location ?? '');
    _emailController = TextEditingController(text: task?.email ?? '');
    _notesController = TextEditingController(text: task?.notes ?? '');
    _selectedDateTime = task?.dateTime ?? DateTime.now().add(const Duration(hours: 1));
    _reminderEnabled = task?.reminderEnabled ?? true;
    _reminderType = task?.reminderType ?? ReminderType.notification;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _emailController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );

    if (result == null) return;

    setState(() {
      _selectedDateTime = DateTime(
        result.year,
        result.month,
        result.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );

    if (result == null) return;

    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        result.hour,
        result.minute,
      );
    });
  }

  void _save() {
    final title = _titleController.text.trim();
    final location = _locationController.text.trim();

    if (title.isEmpty || location.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập tên công việc và địa điểm.'),
        ),
      );
      return;
    }

    final task = Task(
      id: widget.task?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      location: location,
      dateTime: _selectedDateTime,
      reminderEnabled: _reminderEnabled,
      reminderType: _reminderType,
      email: _emailController.text.trim(),
      notes: _notesController.text.trim(),
      isDone: widget.task?.isDone ?? false,
      hasShownReminder: false,
    );

    Navigator.pop(context, task);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.task != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Chỉnh sửa công việc' : 'Thêm công việc'),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF5C6BC0),
                          Color(0xFF7E57C2),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Xem nhanh',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _titleController.text.trim().isEmpty
                              ? 'Tên công việc sẽ hiển thị ở đây'
                              : _titleController.text.trim(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _whiteChip(Icons.schedule_rounded, formatDateTime(_selectedDateTime)),
                            _whiteChip(
                              reminderTypeIcon(_reminderType),
                              _reminderEnabled
                                  ? reminderTypeLabel(_reminderType)
                                  : 'Không bật nhắc việc',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      children: [
                        TextField(
                          controller: _titleController,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Tên công việc *',
                            prefixIcon: Icon(Icons.title_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _locationController,
                          decoration: const InputDecoration(
                            labelText: 'Địa điểm *',
                            prefixIcon: Icon(Icons.place_rounded),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickDate,
                                icon: const Icon(Icons.calendar_month_rounded),
                                label: Text(formatDateOnly(_selectedDateTime)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickTime,
                                icon: const Icon(Icons.access_time_rounded),
                                label: Text(formatTimeOnly(_selectedDateTime)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SwitchListTile(
                          value: _reminderEnabled,
                          onChanged: (value) {
                            setState(() {
                              _reminderEnabled = value;
                            });
                          },
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Bật nhắc việc khi sắp đến giờ',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text('Giữ đúng yêu cầu đề bài'),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<ReminderType>(
                          value: _reminderType,
                          decoration: const InputDecoration(
                            labelText: 'Hình thức nhắc',
                            prefixIcon: Icon(Icons.notifications_rounded),
                          ),
                          items: ReminderType.values.map((type) {
                            return DropdownMenuItem(
                              value: type,
                              child: Text(reminderTypeLabel(type)),
                            );
                          }).toList(),
                          onChanged: _reminderEnabled
                              ? (value) {
                            if (value == null) return;
                            setState(() {
                              _reminderType = value;
                            });
                          }
                              : null,
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: _reminderEnabled && _reminderType == ReminderType.email
                              ? TextField(
                            key: const ValueKey('email-field'),
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email nhận nhắc (nâng cao)',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                          )
                              : const SizedBox.shrink(),
                        ),
                        if (_reminderEnabled && _reminderType == ReminderType.email)
                          const SizedBox(height: 14),
                        TextField(
                          controller: _notesController,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Ghi chú thêm',
                            alignLabelWithHint: true,
                            prefixIcon: Icon(Icons.notes_rounded),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _save,
                            icon: const Icon(Icons.save_rounded),
                            label: Text(isEdit ? 'Lưu thay đổi' : 'Ghi lại công việc'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _whiteChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

String formatDateTime(DateTime dt) {
  final day = dt.day.toString().padLeft(2, '0');
  final month = dt.month.toString().padLeft(2, '0');
  final year = dt.year.toString();
  final hour = dt.hour.toString().padLeft(2, '0');
  final minute = dt.minute.toString().padLeft(2, '0');
  return '$day/$month/$year • $hour:$minute';
}

String formatDateOnly(DateTime dt) {
  final day = dt.day.toString().padLeft(2, '0');
  final month = dt.month.toString().padLeft(2, '0');
  final year = dt.year.toString();
  return '$day/$month/$year';
}

String formatTimeOnly(DateTime dt) {
  final hour = dt.hour.toString().padLeft(2, '0');
  final minute = dt.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String timeLeftText(DateTime dt) {
  final now = DateTime.now();
  final diff = dt.difference(now);

  if (diff.inMinutes < 0) {
    return 'Quá hạn';
  }
  if (diff.inMinutes < 60) {
    return 'Còn ${diff.inMinutes} phút';
  }
  if (diff.inHours < 24) {
    return 'Còn ${diff.inHours} giờ';
  }
  return 'Còn ${diff.inDays} ngày';
}