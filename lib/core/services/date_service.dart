class DateService {

  static String readable(
      DateTime date,
  ){

    return '${date.day}/${date.month}/${date.year}';

  }


  static String time(
      DateTime date,
  ){

    return '${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}';

  }

}
