// =============================================================
// Google Apps Script — Snake & Ladder College Project
// =============================================================
//
// Sheet Name: "Users"
// Column Headers in Row 1:
//   A1: Name | B1: Email | C1: Mobile | D1: Username | E1: Password | F1: CreatedAt
//
// Features & Guarantees:
// 1. User Registration (action === "register"):
//    - Protected by LockService to prevent concurrent race conditions.
//    - Checks if username already exists (case-insensitive & trimmed).
//      e.g., "Parth", "parth", and " PARTH " are treated as identical.
//    - If exists, registration is rejected with:
//      "Username already exists. Please choose another username."
//    - Different users CAN have the exact same password (passwords are NOT required to be unique).
//    - Only appends EXACTLY ONE row upon unique registration.
//
// 2. User Authentication (action === "login"):
//    - Strictly READ-ONLY. NEVER calls sheet.appendRow() or modifies data.
//    - Searches existing rows for username (case-insensitive & trimmed).
//    - Matches the specific user's row password against input password.
//    - Multiple logins will NEVER create duplicate rows or alter existing records.
//
// 3. Unrecognized Action:
//    - Strictly rejected with error. Never modifies the sheet.
//
// 4. Health-Check (doGet):
//    - Test in browser to verify that the active deployment is running.
// =============================================================

function doPost(e) {
  try {
    var contents = (e && e.postData && e.postData.contents) ? e.postData.contents : "{}";
    var data = {};
    try {
      data = JSON.parse(contents);
    } catch (parseErr) {
      data = (e && e.parameter) ? e.parameter : {};
    }

    var sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName("Users");

    // Auto-create "Users" sheet with proper headers if missing
    if (!sheet) {
      sheet = SpreadsheetApp.getActiveSpreadsheet().insertSheet("Users");
      sheet.appendRow(["Name", "Email", "Mobile", "Username", "Password", "CreatedAt"]);
    }

    var action = (data.action || "").toString().trim().toLowerCase();

    // =========================================================
    // ACTION 1: LOGIN VERIFICATION (STRICTLY READ-ONLY)
    // NEVER CALLS sheet.appendRow() OR MODIFIES DATA
    // =========================================================
    if (action === "login") {
      var inputUsername = (data.username || "").toString().trim();
      var inputPassword = (data.password || "").toString();

      if (!inputUsername || !inputPassword) {
        return createJsonResponse({
          "success": false,
          "message": "Username and password are required."
        });
      }

      var rows = sheet.getDataRange().getValues();
      var userFound = false;

      for (var i = 1; i < rows.length; i++) {
        var row = rows[i];
        if (!row || row.length < 5) continue;

        var rowUser = (row[3] || "").toString().trim();
        var rowPass = (row[4] || "").toString();

        if (!rowUser) continue;

        // Case-insensitive & trimmed username comparison
        if (rowUser.toLowerCase() === inputUsername.toLowerCase()) {
          userFound = true;
          // Verify password against this user's registered password
          // (Different accounts can have identical passwords)
          if (rowPass === inputPassword || rowPass.trim() === inputPassword.trim()) {
            var fullName = (row[0] || "").toString().trim() || rowUser;
            var email = (row[1] || "").toString().trim();
            return createJsonResponse({
              "success": true,
              "message": "Login successful",
              "username": rowUser,
              "name": fullName,
              "email": email
            });
          } else {
            return createJsonResponse({
              "success": false,
              "message": "Incorrect password. Please check your password and try again."
            });
          }
        }
      }

      // If username does not exist in any row
      return createJsonResponse({
        "success": false,
        "message": "Access Denied: Only registered users can log in! Please create an account first."
      });
    }

    // =========================================================
    // ACTION 2: USER REGISTRATION (STRICTLY ONE INSERTION)
    // PROTECTED BY LOCKSERVICE AGAINST CONCURRENT DUPLICATES
    // =========================================================
    else if (action === "register") {
      var regName = (data.name || "").toString().trim();
      var regEmail = (data.email || "").toString().trim();
      var regMobile = (data.mobile || "").toString().trim();
      var regUsername = (data.username || "").toString().trim();
      var regPassword = (data.password || "").toString();

      if (!regUsername || !regPassword) {
        return createJsonResponse({
          "success": false,
          "message": "Username and password are required for registration."
        });
      }

      // Acquire script lock to prevent simultaneous registrations from creating duplicate usernames
      var lock = LockService.getScriptLock();
      try {
        var hasLock = lock.tryLock(30000); // Wait up to 30 seconds
        if (!hasLock) {
          return createJsonResponse({
            "success": false,
            "message": "Server is busy processing another registration. Please try again."
          });
        }

        // Check if username already exists in the sheet (case-insensitive & trimmed)
        // e.g., "Parth", "parth", and " PARTH " are treated as equivalent
        var existingRows = sheet.getDataRange().getValues();
        var normalizedNewUser = regUsername.toLowerCase();

        for (var j = 1; j < existingRows.length; j++) {
          var existingRowUser = (existingRows[j][3] || "").toString().trim().toLowerCase();
          if (existingRowUser === normalizedNewUser) {
            return createJsonResponse({
              "success": false,
              "message": "Username already exists. Please choose another username."
            });
          }
        }

        // Different users ARE allowed to have the same password. No password uniqueness check.
        // Append new user record with timestamp - Columns: Name, Email, Mobile, Username, Password, CreatedAt
        sheet.appendRow([
          regName,
          regEmail,
          regMobile,
          regUsername,
          regPassword,
          new Date().toLocaleString()
        ]);

        SpreadsheetApp.flush(); // Ensure row is committed immediately

        return createJsonResponse({
          "success": true,
          "message": "User registered successfully",
          "username": regUsername,
          "name": regName || regUsername
        });

      } finally {
        lock.releaseLock();
      }
    }

    // =========================================================
    // ACTION 3: UNKNOWN ACTION (REJECT WITHOUT MODIFYING SHEET)
    // =========================================================
    else {
      return createJsonResponse({
        "success": false,
        "message": "Invalid request action: '" + action + "'. Supported actions are 'login' and 'register'."
      });
    }

  } catch (error) {
    return createJsonResponse({
      "success": false,
      "message": "Server error: " + error.toString()
    });
  }
}

// Helper to generate consistent JSON responses
function createJsonResponse(responseObject) {
  return ContentService
    .createTextOutput(JSON.stringify(responseObject))
    .setMimeType(ContentService.MimeType.JSON);
}

// =============================================================
// GET Health-Check (Verify deployment directly in browser)
// =============================================================
function doGet(e) {
  try {
    var sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName("Users");
    var userCount = 0;
    if (sheet) {
      var rows = sheet.getDataRange().getValues();
      userCount = Math.max(0, rows.length - 1);
    }
    return createJsonResponse({
      "success": true,
      "message": "Snake & Ladder Google Apps Script API is active and running!",
      "sheet": "Users",
      "registeredUsersCount": userCount,
      "version": "2.1-lockservice-verified",
      "timestamp": new Date().toISOString()
    });
  } catch (err) {
    return createJsonResponse({
      "success": true,
      "message": "Snake & Ladder Google Apps Script API is running!",
      "error": err.toString()
    });
  }
}
