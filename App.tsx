import { StatusBar } from 'expo-status-bar';
import * as ImageManipulator from 'expo-image-manipulator';
import * as ImagePicker from 'expo-image-picker';
import * as Print from 'expo-print';
import * as Sharing from 'expo-sharing';
import React, { useMemo, useState } from 'react';
import {
  ActivityIndicator,
  Alert,
  Image,
  Pressable,
  SafeAreaView,
  ScrollView,
  StyleSheet,
  Text,
  View,
} from 'react-native';
import { buildPrintHtml, paginatePhotos, PASSPORT_SPEC } from './src/sheetLayout';

const PRESET_COUNTS = [1, 4, 6, 8, 12, 25];
const MAX_WIDTH_PX = 900; // >650 DPI at 35mm width, sharp yet lightweight for Android PrintManager

export default function App() {
  const [photoUri, setPhotoUri] = useState<string | null>(null);
  const [photoDataUri, setPhotoDataUri] = useState<string | null>(null);
  const [photoCount, setPhotoCount] = useState<number>(6);
  const [busyAction, setBusyAction] = useState<'pick' | 'print' | 'pdf' | null>(null);

  const pages = useMemo(() => paginatePhotos(photoCount), [photoCount]);
  const firstPageCount = pages[0] ?? 1;

  async function processCroppedAsset(asset: ImagePicker.ImagePickerAsset) {
    const actions: ImageManipulator.Action[] =
      asset.width > MAX_WIDTH_PX ? [{ resize: { width: MAX_WIDTH_PX } }] : [];

    const manipulated = await ImageManipulator.manipulateAsync(asset.uri, actions, {
      compress: 0.95,
      format: ImageManipulator.SaveFormat.JPEG,
      base64: true,
    });

    if (!manipulated.base64) {
      throw new Error('Could not encode image for printing.');
    }

    setPhotoUri(manipulated.uri);
    setPhotoDataUri(`data:image/jpeg;base64,${manipulated.base64}`);
  }

  async function pickPhoto(source: 'gallery' | 'camera') {
    try {
      setBusyAction('pick');

      if (source === 'camera') {
        const perm = await ImagePicker.requestCameraPermissionsAsync();
        if (!perm.granted) {
          Alert.alert('Permission needed', 'Please allow Camera access to take a passport photo.');
          return;
        }
      } else {
        const perm = await ImagePicker.requestMediaLibraryPermissionsAsync();
        if (!perm.granted) {
          Alert.alert('Permission needed', 'Please allow Photo access to pick an image.');
          return;
        }
      }

      const options: ImagePicker.ImagePickerOptions = {
        mediaTypes: ['images'],
        allowsEditing: true,
        aspect: [7, 9], // 35:45 mm India passport ratio
        quality: 1,
      };

      const result =
        source === 'camera'
          ? await ImagePicker.launchCameraAsync(options)
          : await ImagePicker.launchImageLibraryAsync(options);

      if (!result.canceled && result.assets[0]) {
        await processCroppedAsset(result.assets[0]);
      }
    } catch (error) {
      Alert.alert('Could not load photo', error instanceof Error ? error.message : 'Please try again.');
    } finally {
      setBusyAction(null);
    }
  }

  async function handlePrint() {
    if (!photoDataUri) return;
    try {
      setBusyAction('print');
      const html = buildPrintHtml(photoDataUri, photoCount);
      await Print.printAsync({ html });
    } catch (error) {
      Alert.alert('Print failed', error instanceof Error ? error.message : 'Could not open printer.');
    } finally {
      setBusyAction(null);
    }
  }

  async function handleSavePdf() {
    if (!photoDataUri) return;
    try {
      setBusyAction('pdf');
      const html = buildPrintHtml(photoDataUri, photoCount);
      const { uri } = await Print.printToFileAsync({
        html,
        width: 595, // A4 width in PostScript points (210mm)
        height: 842, // A4 height in PostScript points (297mm)
      });

      const canShare = await Sharing.isAvailableAsync();
      if (!canShare) {
        Alert.alert('PDF created', `Saved to: ${uri}`);
        return;
      }

      await Sharing.shareAsync(uri, {
        mimeType: 'application/pdf',
        dialogTitle: 'Save or Share Passport PDF',
        UTI: 'com.adobe.pdf',
      });
    } catch (error) {
      Alert.alert('PDF failed', error instanceof Error ? error.message : 'Could not create PDF.');
    } finally {
      setBusyAction(null);
    }
  }

  const adjustCount = (delta: number) => {
    setPhotoCount((prev) => Math.max(1, Math.min(100, prev + delta)));
  };

  return (
    <SafeAreaView style={styles.safeArea}>
      <StatusBar style="dark" />
      <ScrollView contentContainerStyle={styles.scrollContent} showsVerticalScrollIndicator={false}>
        <View style={styles.header}>
          <Text style={styles.title}>PassPrint</Text>
          <Text style={styles.subtitle}>India Passport (35 × 45 mm) • A4 Sheet</Text>
        </View>

        {/* Step 1: Photo & Crop */}
        <View style={styles.card}>
          <Text style={styles.stepLabel}>1. Choose & Crop Photo</Text>
          {photoUri ? (
            <View style={styles.pickedRow}>
              <Image source={{ uri: photoUri }} style={styles.croppedThumb} resizeMode="cover" />
              <View style={styles.pickedActions}>
                <Text style={styles.readyText}>Cropped to 35 × 45 mm</Text>
                <Pressable
                  style={({ pressed }) => [styles.secondaryBtn, pressed && styles.pressed]}
                  onPress={() => pickPhoto('gallery')}
                  disabled={busyAction !== null}
                >
                  <Text style={styles.secondaryBtnText}>Change / Re-crop</Text>
                </Pressable>
                <Pressable
                  style={({ pressed }) => [styles.secondaryBtn, pressed && styles.pressed]}
                  onPress={() => pickPhoto('camera')}
                  disabled={busyAction !== null}
                >
                  <Text style={styles.secondaryBtnText}>Retake with Camera</Text>
                </Pressable>
              </View>
            </View>
          ) : (
            <View style={styles.buttonRow}>
              <Pressable
                style={({ pressed }) => [styles.pickBtn, styles.primaryBtn, pressed && styles.pressed]}
                onPress={() => pickPhoto('gallery')}
                disabled={busyAction !== null}
              >
                <Text style={styles.primaryBtnText}>Choose Photo</Text>
              </Pressable>
              <Pressable
                style={({ pressed }) => [styles.pickBtn, styles.darkBtn, pressed && styles.pressed]}
                onPress={() => pickPhoto('camera')}
                disabled={busyAction !== null}
              >
                <Text style={styles.primaryBtnText}>Take Photo</Text>
              </Pressable>
            </View>
          )}
        </View>

        {/* Step 2: Count */}
        <View style={styles.card}>
          <Text style={styles.stepLabel}>2. How Many Photos?</Text>
          <View style={styles.stepperRow}>
            <Pressable
              style={({ pressed }) => [styles.stepperBtn, pressed && styles.pressed]}
              onPress={() => adjustCount(-1)}
            >
              <Text style={styles.stepperBtnText}>−</Text>
            </Pressable>
            <View style={styles.countBox}>
              <Text style={styles.countValue}>{photoCount}</Text>
              <Text style={styles.countUnit}>
                {photoCount === 1 ? 'photo' : 'photos'} ({pages.length}{' '}
                {pages.length === 1 ? 'A4 sheet' : 'A4 sheets'})
              </Text>
            </View>
            <Pressable
              style={({ pressed }) => [styles.stepperBtn, pressed && styles.pressed]}
              onPress={() => adjustCount(1)}
            >
              <Text style={styles.stepperBtnText}>+</Text>
            </Pressable>
          </View>

          <View style={styles.presetRow}>
            {PRESET_COUNTS.map((preset) => {
              const active = photoCount === preset;
              return (
                <Pressable
                  key={preset}
                  style={[styles.presetChip, active && styles.presetChipActive]}
                  onPress={() => setPhotoCount(preset)}
                >
                  <Text style={[styles.presetText, active && styles.presetTextActive]}>{preset}</Text>
                </Pressable>
              );
            })}
          </View>
        </View>

        {/* A4 Sheet Preview */}
        <View style={styles.card}>
          <View style={styles.previewHeader}>
            <Text style={styles.stepLabel}>A4 Sheet Preview (with cut lines)</Text>
            {pages.length > 1 && <Text style={styles.pageBadge}>Page 1 of {pages.length}</Text>}
          </View>

          <View style={styles.a4Paper}>
            <View style={styles.a4Grid}>
              {Array.from({ length: firstPageCount }).map((_, idx) => (
                <View key={idx} style={styles.previewCell}>
                  {photoUri ? (
                    <Image source={{ uri: photoUri }} style={styles.previewCellImg} resizeMode="cover" />
                  ) : (
                    <View style={styles.previewPlaceholder} />
                  )}
                </View>
              ))}
            </View>
          </View>
        </View>

        {/* Step 3: Print / Save PDF */}
        <View style={styles.actionCard}>
          <Pressable
            style={({ pressed }) => [
              styles.mainActionBtn,
              styles.primaryBtn,
              !photoDataUri && styles.disabledBtn,
              pressed && styles.pressed,
            ]}
            onPress={handlePrint}
            disabled={!photoDataUri || busyAction !== null}
          >
            {busyAction === 'print' ? (
              <ActivityIndicator color="#ffffff" />
            ) : (
              <Text style={styles.mainActionText}>Print Now</Text>
            )}
          </Pressable>

          <Pressable
            style={({ pressed }) => [
              styles.mainActionBtn,
              styles.greenBtn,
              !photoDataUri && styles.disabledBtn,
              pressed && styles.pressed,
            ]}
            onPress={handleSavePdf}
            disabled={!photoDataUri || busyAction !== null}
          >
            {busyAction === 'pdf' ? (
              <ActivityIndicator color="#ffffff" />
            ) : (
              <Text style={styles.mainActionText}>Save / Share PDF</Text>
            )}
          </Pressable>

          <Text style={styles.tipText}>
            Tip: In the print screen, choose A4 paper and "Actual size" (100%) so each photo prints at exact{' '}
            {PASSPORT_SPEC.photoWidthMm}×{PASSPORT_SPEC.photoHeightMm} mm.
          </Text>
        </View>
      </ScrollView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safeArea: {
    flex: 1,
    backgroundColor: '#F3F5F8',
  },
  scrollContent: {
    padding: 16,
    paddingBottom: 32,
    gap: 14,
  },
  header: {
    paddingTop: 8,
    paddingBottom: 4,
  },
  title: {
    fontSize: 28,
    fontWeight: '800',
    color: '#111827',
  },
  subtitle: {
    fontSize: 14,
    color: '#4B5563',
    marginTop: 2,
  },
  card: {
    backgroundColor: '#FFFFFF',
    borderRadius: 16,
    padding: 16,
    shadowColor: '#000',
    shadowOpacity: 0.05,
    shadowRadius: 8,
    shadowOffset: { width: 0, height: 2 },
    elevation: 2,
  },
  stepLabel: {
    fontSize: 16,
    fontWeight: '700',
    color: '#1F2937',
    marginBottom: 12,
  },
  buttonRow: {
    flexDirection: 'row',
    gap: 12,
  },
  pickBtn: {
    flex: 1,
    paddingVertical: 16,
    borderRadius: 12,
    alignItems: 'center',
  },
  primaryBtn: {
    backgroundColor: '#2563EB',
  },
  darkBtn: {
    backgroundColor: '#1F2937',
  },
  greenBtn: {
    backgroundColor: '#059669',
  },
  disabledBtn: {
    opacity: 0.45,
  },
  pressed: {
    opacity: 0.85,
  },
  primaryBtnText: {
    color: '#FFFFFF',
    fontSize: 16,
    fontWeight: '700',
  },
  pickedRow: {
    flexDirection: 'row',
    gap: 14,
    alignItems: 'center',
  },
  croppedThumb: {
    width: 84,
    height: 108, // 7:9 ratio
    borderRadius: 6,
    borderWidth: 1,
    borderColor: '#D1D5DB',
  },
  pickedActions: {
    flex: 1,
    gap: 8,
  },
  readyText: {
    fontSize: 14,
    fontWeight: '600',
    color: '#059669',
  },
  secondaryBtn: {
    backgroundColor: '#EEF2FF',
    paddingVertical: 10,
    paddingHorizontal: 12,
    borderRadius: 10,
    alignItems: 'center',
  },
  secondaryBtnText: {
    color: '#1D4ED8',
    fontSize: 14,
    fontWeight: '600',
  },
  stepperRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    gap: 12,
  },
  stepperBtn: {
    width: 58,
    height: 58,
    borderRadius: 14,
    backgroundColor: '#E5E7EB',
    alignItems: 'center',
    justifyContent: 'center',
  },
  stepperBtnText: {
    fontSize: 28,
    fontWeight: '700',
    color: '#111827',
  },
  countBox: {
    flex: 1,
    alignItems: 'center',
  },
  countValue: {
    fontSize: 32,
    fontWeight: '800',
    color: '#111827',
  },
  countUnit: {
    fontSize: 13,
    color: '#6B7280',
  },
  presetRow: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 8,
    marginTop: 14,
  },
  presetChip: {
    paddingVertical: 8,
    paddingHorizontal: 14,
    borderRadius: 20,
    backgroundColor: '#F3F4F6',
    borderWidth: 1,
    borderColor: '#E5E7EB',
  },
  presetChipActive: {
    backgroundColor: '#DBEAFE',
    borderColor: '#2563EB',
  },
  presetText: {
    fontSize: 14,
    fontWeight: '600',
    color: '#374151',
  },
  presetTextActive: {
    color: '#1D4ED8',
  },
  previewHeader: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  pageBadge: {
    fontSize: 12,
    fontWeight: '600',
    color: '#4B5563',
    marginBottom: 12,
  },
  a4Paper: {
    width: '100%',
    aspectRatio: 210 / 297,
    backgroundColor: '#FFFFFF',
    borderWidth: 1,
    borderColor: '#D1D5DB',
    borderRadius: 6,
    padding: '4.8%', // ~10mm on 210mm
  },
  a4Grid: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 5,
  },
  previewCell: {
    width: '17.8%', // 5 columns with gaps inside printable area
    aspectRatio: 35 / 45,
    borderWidth: 1,
    borderStyle: 'dashed',
    borderColor: '#6B7280',
    overflow: 'hidden',
  },
  previewCellImg: {
    width: '100%',
    height: '100%',
  },
  previewPlaceholder: {
    flex: 1,
    backgroundColor: '#F3F4F6',
  },
  actionCard: {
    gap: 10,
  },
  mainActionBtn: {
    paddingVertical: 18,
    borderRadius: 14,
    alignItems: 'center',
    justifyContent: 'center',
  },
  mainActionText: {
    color: '#FFFFFF',
    fontSize: 18,
    fontWeight: '800',
  },
  tipText: {
    fontSize: 12,
    color: '#6B7280',
    textAlign: 'center',
    lineHeight: 18,
    marginTop: 4,
  },
});
