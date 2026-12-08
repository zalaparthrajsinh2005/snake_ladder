import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import 'package:snake_ladder/models/user_model.dart';

part 'api_service.g.dart';

// ============================================================
// GOOGLE APPS SCRIPT WEB APP URL
// ============================================================

const String baseUrl =
    'https://script.google.com/macros/s/AKfycbzUSMKVXi4KtesIUQACzZEhz-p-SuUGRayV5_XhGZw4LV23HbDNxSRtni8kqijgxPuI/exec';

// ============================================================
// API SERVICE
// ============================================================

@RestApi(baseUrl: baseUrl)
abstract class ApiService {

  factory ApiService(
      Dio dio, {
        String baseUrl,
      }) = _ApiService;


  // ==========================================================
  // REGISTER USER
  // ==========================================================

  @POST("/")
  Future<dynamic> registerUser(
      @Body() UserModel user,
      );


  // ==========================================================
  // LOGIN USER
  // ==========================================================

  @POST("/")
  Future<dynamic> loginUser(
      @Body() Map<String, dynamic> data,
      );
}


// ============================================================
// CREATE API SERVICE
// ============================================================

ApiService createApiService() {

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,

      connectTimeout:
      const Duration(seconds: 15),

      receiveTimeout:
      const Duration(seconds: 15),

      contentType:
      'application/json',

      responseType:
      ResponseType.json,
    ),
  );


  // ==========================================================
  // INTERCEPTORS
  // ==========================================================

  dio.interceptors.add(

    InterceptorsWrapper(

      // ======================================================
      // REQUEST
      // ======================================================

      onRequest: (options, handler) {
        if (options.path == '/') {
          options.path = '';
        }
        return handler.next(options);
      },

      // ======================================================
      // RESPONSE: Normalize String to JSON Map
      // ======================================================
      onResponse: (response, handler) {
        if (response.data is String) {
          try {
            response.data = jsonDecode(response.data as String);
          } catch (_) {}
        }
        return handler.next(response);
      },

      // ======================================================
      // ERROR / REDIRECT
      // ======================================================

      onError: (
          DioException err,
          handler,
          ) async {

        if (
        err.response != null &&
            (
                err.response!.statusCode == 302 ||
                    err.response!.statusCode == 301 ||
                    err.response!.statusCode == 307
            )
        ) {

          final location =
          err.response!.headers.value(
            'location',
          );


          if (
          location != null &&
              location.isNotEmpty
          ) {

            try {

              final redirectDio = Dio(

                BaseOptions(
                  connectTimeout:
                  const Duration(seconds: 15),

                  receiveTimeout:
                  const Duration(seconds: 15),
                ),

              );


              final redirectResponse =
              await redirectDio.get(
                location,
              );


              var data =
                  redirectResponse.data;


              if (data is String) {

                try {

                  data = jsonDecode(data);

                } catch (_) {}

              }


              final resolvedResponse =
              Response(

                requestOptions:
                err.requestOptions,

                data:
                data,

                statusCode:
                redirectResponse.statusCode,

                statusMessage:
                redirectResponse.statusMessage,

                headers:
                redirectResponse.headers,
              );


              return handler.resolve(
                resolvedResponse,
              );

            } catch (e) {

              return handler.next(err);
            }
          }
        }


        return handler.next(err);
      },
    ),
  );


  return ApiService(dio);
}